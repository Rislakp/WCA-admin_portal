import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../model/student_model.dart';

/// Canonical UI plan options for White Coat Academy subscription management.
class SubscriptionPlanSpec {
  final String name;
  final String durationLabel;
  final int months;
  final double defaultAmount;

  const SubscriptionPlanSpec({
    required this.name,
    required this.durationLabel,
    required this.months,
    required this.defaultAmount,
  });

  static const SubscriptionPlanSpec monthly = SubscriptionPlanSpec(
    name: 'Monthly',
    durationLabel: '1 Month',
    months: 1,
    defaultAmount: 1199,
  );

  static const SubscriptionPlanSpec quarterly = SubscriptionPlanSpec(
    name: 'Quarterly',
    durationLabel: '3 Months',
    months: 3,
    defaultAmount: 2999,
  );

  static const SubscriptionPlanSpec halfYearly = SubscriptionPlanSpec(
    name: 'Half Yearly',
    durationLabel: '6 Months',
    months: 6,
    defaultAmount: 4999,
  );

  static const SubscriptionPlanSpec yearly = SubscriptionPlanSpec(
    name: 'Yearly',
    durationLabel: '12 Months',
    months: 12,
    defaultAmount: 7999,
  );

  static const SubscriptionPlanSpec none = SubscriptionPlanSpec(
    name: 'None',
    durationLabel: '—',
    months: 0,
    defaultAmount: 0,
  );

  static const List<String> allPlans = [
    'Quarterly',
    'Half Yearly',
    'Yearly',
    'None',
  ];

  static const List<String> selectableRenewalPlans = [
    'Quarterly',
    'Half Yearly',
    'Yearly',
  ];

  static SubscriptionPlanSpec fromName(String? raw) {
    final normalized = (raw ?? '')
        .trim()
        .toLowerCase()
        .replaceAll('_', ' ')
        .replaceAll('-', ' ')
        .replaceAll(RegExp(r'\s+'), ' ');
    if (normalized.contains('quarter') || normalized == '3 months') {
      return quarterly;
    }
    if (normalized.contains('half') || normalized == '6 months') {
      return halfYearly;
    }
    if (normalized.contains('year') ||
        normalized.contains('annual') ||
        normalized == '12 months') {
      return yearly;
    }
    if (normalized == 'none' ||
        normalized == 'no plan' ||
        normalized == 'no subscription' ||
        normalized == 'free' ||
        normalized == 'null' ||
        normalized == '-' ||
        normalized == '—' ||
        normalized.isEmpty) {
      return none;
    }
    // Map legacy tiers cleanly without losing display clarity
    if (normalized.contains('vip') || normalized.contains('pro')) return yearly;
    if (normalized.contains('month') || normalized.contains('basic')) {
      return monthly;
    }
    return quarterly;
  }

  /// Normalizes plan names strictly for display/filtering without inventing
  /// Quarterly/Yearly for unknown/legacy plan labels such as Monthly or VIP.
  static String normalizePlanForFilter(String? raw) {
    final trimmed = (raw ?? '').trim();
    final collapsed = trimmed
        .toLowerCase()
        .replaceAll('_', ' ')
        .replaceAll('-', ' ')
        .replaceAll(RegExp(r'\s+'), ' ');
    if (collapsed.isEmpty ||
        collapsed == 'none' ||
        collapsed == 'no plan' ||
        collapsed == 'no subscription' ||
        collapsed == 'free' ||
        collapsed == 'null' ||
        collapsed == '-' ||
        collapsed == '—') {
      return 'No Plan';
    }
    if (collapsed == 'monthly' ||
        collapsed == '1 month' ||
        collapsed == '1 months') {
      return 'Monthly';
    }
    if (collapsed == 'quarterly' ||
        collapsed.contains('quarter') ||
        collapsed == '3 months') {
      return 'Quarterly';
    }
    if (collapsed == 'half yearly' ||
        collapsed.contains('half') ||
        collapsed == '6 months') {
      return 'Half Yearly';
    }
    if (collapsed == 'yearly' ||
        collapsed.contains('year') ||
        collapsed.contains('annual') ||
        collapsed == '12 months') {
      return 'Yearly';
    }
    return trimmed;
  }

  static String normalizePlanName(String? raw) {
    final trimmed = (raw ?? '').trim();
    if (trimmed.isEmpty) return 'None';
    final spec = fromName(trimmed);
    return spec.name;
  }
}

/// Date math & formatting helpers for UI subscription timelines.
class SubscriptionDateHelper {
  SubscriptionDateHelper._();

  static DateTime dateOnly(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  static String formatShort(DateTime? dt) {
    if (dt == null) return '-';
    return DateFormat('d MMM y').format(dt);
  }

  static String formatLong(DateTime? dt) {
    if (dt == null) return '-';
    return DateFormat('d MMMM y').format(dt);
  }

  /// Adds [months] while clamping the day of month to avoid overflowing short months.
  static DateTime addMonths(DateTime startDate, int months) {
    if (months <= 0) return dateOnly(startDate);
    final totalMonths = (startDate.year * 12) + (startDate.month - 1) + months;
    final targetYear = totalMonths ~/ 12;
    final targetMonth = (totalMonths % 12) + 1;
    final maxDayInTargetMonth = DateTime(targetYear, targetMonth + 1, 0).day;
    final targetDay =
        startDate.day > maxDayInTargetMonth ? maxDayInTargetMonth : startDate.day;
    return DateTime(targetYear, targetMonth, targetDay);
  }

  static DateTime? calculateExpiryDate(
    DateTime? startDate,
    String planName, {
    int? durationDays,
  }) {
    if (startDate == null) return null;
    if (SubscriptionPlanSpec.normalizePlanForFilter(planName) == 'No Plan') {
      return null;
    }
    if (durationDays != null && durationDays > 0) {
      return dateOnly(startDate).add(Duration(days: durationDays));
    }
    final spec = SubscriptionPlanSpec.fromName(planName);
    if (spec.months <= 0) return null;
    return addMonths(startDate, spec.months);
  }

  /// Computes Renewal Start & Expiry dates following both before/after-expiry rules:
  /// - Before or on expiry: starts the day after [currentExpiry]
  /// - After expiry (or no current expiry): starts on [renewalDate]
  static ({DateTime startDate, DateTime expiryDate, bool isBeforeExpiry})
      calculateRenewalDates({
    required DateTime? currentExpiry,
    required DateTime renewalDate,
    required String newPlanName,
  }) {
    final cleanRenewal = dateOnly(renewalDate);
    final bool hasActiveOrFutureExpiry = currentExpiry != null &&
        !cleanRenewal.isAfter(dateOnly(currentExpiry));

    final DateTime newStart = hasActiveOrFutureExpiry
        ? dateOnly(currentExpiry).add(const Duration(days: 1))
        : cleanRenewal;
    final DateTime newExpiry =
        calculateExpiryDate(newStart, newPlanName) ?? newStart;

    return (
      startDate: newStart,
      expiryDate: newExpiry,
      isBeforeExpiry: hasActiveOrFutureExpiry,
    );
  }

  static String computeStatus({
    required String plan,
    required DateTime? startDate,
    required DateTime? expiryDate,
    DateTime? referenceDate,
  }) {
    final normPlan = plan.trim().toLowerCase();
    if (normPlan == 'none' ||
        normPlan == 'no subscription' ||
        expiryDate == null) {
      return 'No Subscription';
    }
    final ref = dateOnly(referenceDate ?? DateTime.now());
    final exp = dateOnly(expiryDate);
    final diffDays = exp.difference(ref).inDays;
    if (diffDays <= 0) return 'Expired';
    if (diffDays <= 14) return 'Expiring Soon';
    return 'Active';
  }

  static int computeRemainingDays({
    required String status,
    required DateTime? expiryDate,
    DateTime? referenceDate,
  }) {
    if (expiryDate == null || status == 'Expired' || status == 'No Subscription') {
      return 0;
    }
    final ref = dateOnly(referenceDate ?? DateTime.now());
    final exp = dateOnly(expiryDate);
    final diff = exp.difference(ref).inDays;
    return diff < 0 ? 0 : diff;
  }
}

/// One historical or current subscription renewal entry.
class SubscriptionRenewalRecord {
  final String id;
  final String plan;
  final DateTime startDate;
  final DateTime expiryDate;
  final String paymentStatus; // Paid | Pending | Failed
  final DateTime renewalDate;
  final String status; // Active | Expiring Soon | Expired
  final double amount;
  final String paymentMethod;
  final String transactionReference;

  const SubscriptionRenewalRecord({
    required this.id,
    required this.plan,
    required this.startDate,
    required this.expiryDate,
    required this.paymentStatus,
    required this.renewalDate,
    required this.status,
    this.amount = 0,
    this.paymentMethod = 'UPI',
    this.transactionReference = '',
  });
}

/// Complete UI subscription state attached to a student row / details modal.
class StudentSubscriptionUiData {
  final String plan; // Quarterly | Half Yearly | Yearly | None
  final DateTime? startDate;
  final DateTime? expiryDate;
  final String subscriptionStatus; // Active | Expiring Soon | Expired | No Subscription
  final int remainingDays;
  final String paymentStatus; // Paid | Pending | Failed
  final List<SubscriptionRenewalRecord> renewalHistory;
  final bool isExpiryDerived;
  final String? expiryDerivedTooltip;

  const StudentSubscriptionUiData({
    required this.plan,
    required this.startDate,
    required this.expiryDate,
    required this.subscriptionStatus,
    required this.remainingDays,
    this.paymentStatus = 'Paid',
    this.renewalHistory = const [],
    this.isExpiryDerived = false,
    this.expiryDerivedTooltip,
  });

  bool get hasSubscription => subscriptionStatus != 'No Subscription';

  String get durationLabel =>
      hasSubscription ? SubscriptionPlanSpec.fromName(plan).durationLabel : '-';

  double get validityProgress {
    if (!hasSubscription || startDate == null || expiryDate == null) return 0.0;
    if (subscriptionStatus == 'Expired') return 0.0;
    final totalDays = expiryDate!.difference(startDate!).inDays;
    if (totalDays <= 0) return 0.0;
    return (remainingDays / totalDays).clamp(0.0, 1.0);
  }
}

/// UI Notification model for Admin subscription reminders/alerts.
class SubscriptionNotificationItem {
  final String id;
  final String title;
  final String studentName;
  final String studentEmail;
  final String message;
  final DateTime date;
  final String type; // Reminder | Expired | Renewed
  final bool isRead;
  final int? daysRemaining;
  final bool reminderSent;

  const SubscriptionNotificationItem({
    required this.id,
    required this.title,
    required this.studentName,
    this.studentEmail = '',
    required this.message,
    required this.date,
    required this.type,
    this.isRead = false,
    this.daysRemaining,
    this.reminderSent = false,
  });

  SubscriptionNotificationItem copyWith({
    bool? isRead,
    bool? reminderSent,
    DateTime? date,
    String? message,
  }) {
    return SubscriptionNotificationItem(
      id: id,
      title: title,
      studentName: studentName,
      studentEmail: studentEmail,
      message: message ?? this.message,
      date: date ?? this.date,
      type: type,
      isRead: isRead ?? this.isRead,
      daysRemaining: daysRemaining,
      reminderSent: reminderSent ?? this.reminderSent,
    );
  }
}

/// Mock Expiring Soon item displayed on Admin Dashboard Subscription Overview.
class ExpiringSoonStudentItem {
  final StudentModel student;
  final String plan;
  final DateTime expiryDate;
  final int remainingDays;

  const ExpiringSoonStudentItem({
    required this.student,
    required this.plan,
    required this.expiryDate,
    required this.remainingDays,
  });
}

enum WcaBadgeVariant {
  active,
  expiringSoon,
  expired,
  noSubscription,
  pendingPayment,
  paid,
  failed,
  pendingApproval,
  approved,
  rejected,
}

/// Shared status badge implementing the exact Section 10 color design system.
class WcaStatusBadge extends StatelessWidget {
  final String label;
  final WcaBadgeVariant? variant;
  final bool compact;

  const WcaStatusBadge({
    super.key,
    required this.label,
    this.variant,
    this.compact = false,
  });

  factory WcaStatusBadge.subscription(String status, {bool compact = false}) {
    final norm = status.trim().toLowerCase();
    WcaBadgeVariant v;
    if (norm == 'active') {
      v = WcaBadgeVariant.active;
    } else if (norm.contains('expiring')) {
      v = WcaBadgeVariant.expiringSoon;
    } else if (norm == 'expired') {
      v = WcaBadgeVariant.expired;
    } else {
      v = WcaBadgeVariant.noSubscription;
    }
    return WcaStatusBadge(label: status, variant: v, compact: compact);
  }

  factory WcaStatusBadge.approval(String status, {bool compact = false}) {
    final norm = status.trim().toLowerCase();
    WcaBadgeVariant v;
    if (norm == 'approved' || norm == 'active') {
      v = WcaBadgeVariant.approved;
    } else if (norm == 'rejected') {
      v = WcaBadgeVariant.rejected;
    } else {
      v = WcaBadgeVariant.pendingApproval;
    }
    final display = (norm == 'active')
        ? 'Approved'
        : (status.trim().isEmpty ? 'Pending' : status.trim());
    return WcaStatusBadge(label: display, variant: v, compact: compact);
  }

  factory WcaStatusBadge.payment(String status, {bool compact = false}) {
    final norm = status.trim().toLowerCase();
    WcaBadgeVariant v;
    if (norm == 'paid') {
      v = WcaBadgeVariant.paid;
    } else if (norm == 'failed') {
      v = WcaBadgeVariant.failed;
    } else {
      v = WcaBadgeVariant.pendingPayment;
    }
    return WcaStatusBadge(label: status, variant: v, compact: compact);
  }

  ({Color bg, Color text, Color dot}) _resolveColors() {
    final resolved = variant ?? _inferVariant(label);
    switch (resolved) {
      case WcaBadgeVariant.active:
      case WcaBadgeVariant.paid:
      case WcaBadgeVariant.approved:
        return (
          bg: const Color(0xFFE6FDF4),
          text: const Color(0xFF047857),
          dot: const Color(0xFF10B981),
        );
      case WcaBadgeVariant.expiringSoon:
      case WcaBadgeVariant.pendingApproval:
        return (
          bg: const Color(0xFFFFF7ED),
          text: const Color(0xFFC2410C),
          dot: const Color(0xFFF97316),
        );
      case WcaBadgeVariant.pendingPayment:
        return (
          bg: const Color(0xFFFEFCE8),
          text: const Color(0xFFA16207),
          dot: const Color(0xFFEAB308),
        );
      case WcaBadgeVariant.expired:
      case WcaBadgeVariant.failed:
      case WcaBadgeVariant.rejected:
        return (
          bg: const Color(0xFFFEF2F2),
          text: const Color(0xFFB91C1C),
          dot: const Color(0xFFEF4444),
        );
      case WcaBadgeVariant.noSubscription:
        return (
          bg: const Color(0xFFF3F4F6),
          text: const Color(0xFF4B5563),
          dot: const Color(0xFF9CA3AF),
        );
    }
  }

  WcaBadgeVariant _inferVariant(String raw) {
    final s = raw.trim().toLowerCase();
    if (s == 'active' || s == 'paid' || s == 'approved') {
      return WcaBadgeVariant.active;
    }
    if (s.contains('expiring')) return WcaBadgeVariant.expiringSoon;
    if (s == 'pending payment') return WcaBadgeVariant.pendingPayment;
    if (s == 'pending') return WcaBadgeVariant.pendingApproval;
    if (s == 'expired' || s == 'failed' || s == 'rejected') {
      return WcaBadgeVariant.expired;
    }
    return WcaBadgeVariant.noSubscription;
  }

  @override
  Widget build(BuildContext context) {
    final colors = _resolveColors();
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 4 : 5,
      ),
      decoration: BoxDecoration(
        color: colors.bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: colors.dot.withValues(alpha: 0.25), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: colors.dot, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: colors.text,
              fontSize: compact ? 12.5 : 13.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// Local UI-only state store managing mock subscription details, renewal records,
/// dashboard summary stats, and admin notifications without touching backend APIs.
class SubscriptionUiStore extends ChangeNotifier {
  SubscriptionUiStore._() {
    _seedInitialState();
  }

  static final SubscriptionUiStore instance = SubscriptionUiStore._();

  final Map<String, StudentSubscriptionUiData> _overridesByKey = {};
  final List<SubscriptionNotificationItem> _notifications = [];

  int _activeSubscriptionsCount = 245;
  int _expiringSoonCount = 18;
  int _expiredSubscriptionsCount = 32;
  int _pendingRenewalsCount = 12;

  int get activeSubscriptionsCount => _activeSubscriptionsCount;
  int get expiringSoonCount => _expiringSoonCount;
  int get expiredSubscriptionsCount => _expiredSubscriptionsCount;
  int get pendingRenewalsCount => _pendingRenewalsCount;

  List<SubscriptionNotificationItem> get notifications =>
      List.unmodifiable(_notifications);

  int get unreadNotificationCount =>
      _notifications.where((n) => !n.isRead).length;

  /// Reference date matching the portal's sample timelines (24 Dec 2026).
  static final DateTime sampleReferenceDate = DateTime(2026, 12, 24);

  /// Sample student records required by the UI specification.
  static final List<StudentModel> sampleStudents = [
    StudentModel(
      id: 'sample_ananya',
      name: 'Ananya Krishna',
      email: 'ananya.krishna@whitecoat.edu',
      phone: '+91 98470 11223',
      qualification: 'BHMS',
      collegeName: 'Government Homeopathic Medical College, Calicut',
      course: 'AIAPGET',
      subscription: 'Quarterly',
      isApproved: true,
      accountStatus: 'Approved',
      status: 'Approved',
      avatarText: 'AK',
    ),
    StudentModel(
      id: 'sample_rahul',
      name: 'Rahul P',
      email: 'rahul.p@whitecoat.edu',
      phone: '+91 98470 44556',
      qualification: 'BHMS',
      collegeName: 'Nehru Homeopathic Medical College',
      course: 'KPSC',
      subscription: 'Yearly',
      isApproved: true,
      accountStatus: 'Approved',
      status: 'Approved',
      avatarText: 'RP',
    ),
    StudentModel(
      id: 'sample_arjun',
      name: 'Arjun M',
      email: 'arjun.m@whitecoat.edu',
      phone: '+91 97450 77889',
      qualification: 'MD (Hom)',
      collegeName: 'Fr. Muller Homeopathic Medical College',
      course: 'COMBO COURSE',
      subscription: 'Half Yearly',
      isApproved: true,
      accountStatus: 'Approved',
      status: 'Approved',
      avatarText: 'AM',
    ),
    StudentModel(
      id: 'sample_neha',
      name: 'Neha S',
      email: 'neha.s@whitecoat.edu',
      phone: '+91 96320 99001',
      qualification: 'BHMS',
      collegeName: 'Calcutta Homeopathic Medical College',
      course: 'AIAPGET',
      subscription: 'Yearly',
      isApproved: false,
      accountStatus: 'Pending',
      status: 'Pending',
      avatarText: 'NS',
    ),
  ];

  /// Resets store back to initial sample state (for widget tests).
  void resetForTesting() {
    _overridesByKey.clear();
    _notifications.clear();
    _activeSubscriptionsCount = 245;
    _expiringSoonCount = 18;
    _expiredSubscriptionsCount = 32;
    _pendingRenewalsCount = 12;
    _seedInitialState();
    notifyListeners();
  }

  void _seedInitialState() {
    // 1. Ananya Krishna — Active Quarterly (24 Dec 2026 -> 24 Mar 2027)
    _overridesByKey['sample_ananya'] = StudentSubscriptionUiData(
      plan: 'Quarterly',
      startDate: DateTime(2026, 12, 24),
      expiryDate: DateTime(2027, 3, 24),
      subscriptionStatus: 'Active',
      remainingDays: 90,
      paymentStatus: 'Paid',
      renewalHistory: [
        SubscriptionRenewalRecord(
          id: 'ren-ak-1',
          plan: 'Quarterly',
          startDate: DateTime(2026, 12, 24),
          expiryDate: DateTime(2027, 3, 24),
          paymentStatus: 'Paid',
          renewalDate: DateTime(2026, 12, 24),
          status: 'Active',
          amount: 2999,
          paymentMethod: 'UPI',
          transactionReference: 'WCA-TXN-8401',
        ),
      ],
    );

    // 2. Rahul P — Expiring Soon Yearly (24 Dec 2025 -> 24 Dec 2026)
    _overridesByKey['sample_rahul'] = StudentSubscriptionUiData(
      plan: 'Yearly',
      startDate: DateTime(2025, 12, 24),
      expiryDate: DateTime(2026, 12, 24),
      subscriptionStatus: 'Expiring Soon',
      remainingDays: 3,
      paymentStatus: 'Paid',
      renewalHistory: [
        SubscriptionRenewalRecord(
          id: 'ren-rp-1',
          plan: 'Yearly',
          startDate: DateTime(2025, 12, 24),
          expiryDate: DateTime(2026, 12, 24),
          paymentStatus: 'Paid',
          renewalDate: DateTime(2025, 12, 24),
          status: 'Expiring Soon',
          amount: 7999,
          paymentMethod: 'NetBanking',
          transactionReference: 'WCA-TXN-5120',
        ),
      ],
    );

    // 3. Arjun M — Expired Half Yearly (24 Jun 2026 -> 24 Dec 2026)
    _overridesByKey['sample_arjun'] = StudentSubscriptionUiData(
      plan: 'Half Yearly',
      startDate: DateTime(2026, 6, 24),
      expiryDate: DateTime(2026, 12, 24),
      subscriptionStatus: 'Expired',
      remainingDays: 0,
      paymentStatus: 'Paid',
      renewalHistory: [
        SubscriptionRenewalRecord(
          id: 'ren-am-1',
          plan: 'Quarterly',
          startDate: DateTime(2026, 3, 24),
          expiryDate: DateTime(2026, 6, 24),
          paymentStatus: 'Paid',
          renewalDate: DateTime(2026, 3, 24),
          status: 'Expired',
          amount: 2999,
          paymentMethod: 'Card',
          transactionReference: 'WCA-TXN-3912',
        ),
        SubscriptionRenewalRecord(
          id: 'ren-am-2',
          plan: 'Half Yearly',
          startDate: DateTime(2026, 6, 24),
          expiryDate: DateTime(2026, 12, 24),
          paymentStatus: 'Paid',
          renewalDate: DateTime(2026, 6, 24),
          status: 'Expired',
          amount: 4999,
          paymentMethod: 'UPI',
          transactionReference: 'WCA-TXN-6240',
        ),
      ],
    );

    // 4. Neha S — No Subscription (Pending Approval)
    _overridesByKey['sample_neha'] = const StudentSubscriptionUiData(
      plan: 'Yearly',
      startDate: null,
      expiryDate: null,
      subscriptionStatus: 'No Subscription',
      remainingDays: 0,
      paymentStatus: 'Pending',
      renewalHistory: [],
    );

    // 5. Dr. Salma Nazir T P — Active Yearly with 3-entry Renewal History
    _overridesByKey['dr. salma nazir t p'] = StudentSubscriptionUiData(
      plan: 'Yearly',
      startDate: DateTime(2026, 12, 24),
      expiryDate: DateTime(2027, 12, 24),
      subscriptionStatus: 'Active',
      remainingDays: 365,
      paymentStatus: 'Paid',
      renewalHistory: [
        SubscriptionRenewalRecord(
          id: 'ren-sn-1',
          plan: 'Quarterly',
          startDate: DateTime(2026, 3, 24),
          expiryDate: DateTime(2026, 6, 24),
          paymentStatus: 'Paid',
          renewalDate: DateTime(2026, 3, 24),
          status: 'Expired',
          amount: 2999,
          paymentMethod: 'UPI',
          transactionReference: 'WCA-TXN-1011',
        ),
        SubscriptionRenewalRecord(
          id: 'ren-sn-2',
          plan: 'Half Yearly',
          startDate: DateTime(2026, 6, 25),
          expiryDate: DateTime(2026, 12, 25),
          paymentStatus: 'Paid',
          renewalDate: DateTime(2026, 6, 25),
          status: 'Expired',
          amount: 4999,
          paymentMethod: 'Card',
          transactionReference: 'WCA-TXN-2045',
        ),
        SubscriptionRenewalRecord(
          id: 'ren-sn-3',
          plan: 'Yearly',
          startDate: DateTime(2026, 12, 26),
          expiryDate: DateTime(2027, 12, 26),
          paymentStatus: 'Paid',
          renewalDate: DateTime(2026, 12, 20),
          status: 'Active',
          amount: 7999,
          paymentMethod: 'NetBanking',
          transactionReference: 'WCA-TXN-9088',
        ),
      ],
    );

    // Seed Subscription Notifications (Reminders, Expired, Renewed)
    _notifications.addAll([
      SubscriptionNotificationItem(
        id: 'notif-1',
        title: 'Upcoming Expiry Reminder — 7 Days Remaining',
        studentName: 'Dr. Kavya Nair',
        studentEmail: 'kavya.nair@whitecoat.edu',
        message:
            'Quarterly plan expires on 31 Dec 2026 (7 days remaining). Send a renewal reminder to keep AIAPGET access uninterrupted.',
        date: DateTime(2026, 12, 24, 9, 30),
        type: 'Reminder',
        daysRemaining: 7,
        isRead: false,
      ),
      SubscriptionNotificationItem(
        id: 'notif-2',
        title: 'Upcoming Expiry Reminder — 3 Days Remaining',
        studentName: 'Rahul P',
        studentEmail: 'rahul.p@whitecoat.edu',
        message:
            'Yearly subscription is nearing expiry in 3 days. Notify student with early renewal options.',
        date: DateTime(2026, 12, 24, 10, 15),
        type: 'Reminder',
        daysRemaining: 3,
        isRead: false,
      ),
      SubscriptionNotificationItem(
        id: 'notif-3',
        title: 'Urgent Expiry Reminder — 1 Day Remaining',
        studentName: 'Meera Krishnan',
        studentEmail: 'meera.k@whitecoat.edu',
        message:
            'Half Yearly plan expires tomorrow (1 day remaining). Immediate renewal reminder recommended.',
        date: DateTime(2026, 12, 24, 11, 0),
        type: 'Reminder',
        daysRemaining: 1,
        isRead: false,
      ),
      SubscriptionNotificationItem(
        id: 'notif-4',
        title: 'Subscription Expired',
        studentName: 'Arjun M',
        studentEmail: 'arjun.m@whitecoat.edu',
        message:
            'Half Yearly subscription expired on 24 Dec 2026. Course and mock test access moved to grace hold.',
        date: DateTime(2026, 12, 24, 8, 0),
        type: 'Expired',
        daysRemaining: 0,
        isRead: true,
      ),
      SubscriptionNotificationItem(
        id: 'notif-5',
        title: 'Subscription Renewed Successfully',
        studentName: 'Ananya Krishna',
        studentEmail: 'ananya.krishna@whitecoat.edu',
        message:
            'Quarterly subscription renewed for 3 Months (24 Dec 2026 – 24 Mar 2027). Payment marked Paid via UPI.',
        date: DateTime(2026, 12, 24, 7, 45),
        type: 'Renewed',
        isRead: true,
      ),
    ]);
  }

  List<String> _lookupKeysFor(StudentModel student) {
    final keys = <String>[];
    if (student.id.trim().isNotEmpty) keys.add(student.id.trim().toLowerCase());
    if (student.email.trim().isNotEmpty) {
      keys.add(student.email.trim().toLowerCase());
    }
    if (student.name.trim().isNotEmpty) {
      keys.add(student.name.trim().toLowerCase());
    }
    return keys;
  }

  /// Resolves subscription state strictly from explicit overrides (sample presets
  /// or admin edits/renewals in this session) or directly from [student]'s actual
  /// API/model subscription fields. Never derives subscription status from
  /// [studentApprovalStatus] and never invents random hash buckets/dates.
  StudentSubscriptionUiData resolveForStudent(StudentModel student) {
    for (final key in _lookupKeysFor(student)) {
      final hit = _overridesByKey[key];
      if (hit != null) return hit;
    }

    final rawSubPlan = student.subscriptionDetails.type.trim().isNotEmpty
        ? student.subscriptionDetails.type.trim()
        : student.subscription.trim();
    final filterPlan = SubscriptionPlanSpec.normalizePlanForFilter(rawSubPlan);

    final DateTime? apiStartDate =
        student.subscriptionDetails.startDate ??
        student.subscriptionDetails.joinedDate;
    final DateTime? apiExpiryDate = student.subscriptionDetails.expiryDate;
    final int? apiRemainingDays = student.subscriptionDetails.remainingDays;

    if (filterPlan == 'No Plan') {
      return const StudentSubscriptionUiData(
        plan: 'No Plan',
        startDate: null,
        expiryDate: null,
        subscriptionStatus: 'No Subscription',
        remainingDays: 0,
        paymentStatus: 'Pending',
        renewalHistory: [],
      );
    }

    final String rawSubStatus = student.subscriptionDetails.status
        .trim()
        .toLowerCase()
        .replaceAll('_', ' ')
        .replaceAll('-', ' ')
        .replaceAll(RegExp(r'\s+'), ' ');

    String resolvedStatus;
    if (apiExpiryDate != null) {
      resolvedStatus = SubscriptionDateHelper.computeStatus(
        plan: filterPlan,
        startDate: apiStartDate,
        expiryDate: apiExpiryDate,
        referenceDate: DateTime.now(),
      );
    } else if (rawSubStatus == 'active' ||
        rawSubStatus == 'approved' ||
        rawSubStatus == 'trial') {
      resolvedStatus = 'Active';
    } else if (rawSubStatus == 'expiring soon' ||
        rawSubStatus.contains('expiring')) {
      resolvedStatus = 'Expiring Soon';
    } else if (rawSubStatus == 'expired') {
      resolvedStatus = 'Expired';
    } else {
      resolvedStatus = 'No Subscription';
    }

    final int remDays = apiRemainingDays ??
        SubscriptionDateHelper.computeRemainingDays(
          status: resolvedStatus,
          expiryDate: apiExpiryDate,
          referenceDate: DateTime.now(),
        );

    final DateTime? fallbackStartBase = apiStartDate ?? student.createdAt;
    final int? customDurationDays = student.subscriptionDetails.durationDays;
    DateTime? effectiveExpiryDate =
        resolvedStatus == 'No Subscription' ? null : apiExpiryDate;
    bool isExpiryDerived = false;
    String? expiryDerivedTooltip;

    if (resolvedStatus != 'No Subscription' &&
        apiExpiryDate == null &&
        fallbackStartBase != null) {
      final derived = SubscriptionDateHelper.calculateExpiryDate(
        fallbackStartBase,
        filterPlan,
        durationDays: customDurationDays,
      );
      if (derived != null) {
        effectiveExpiryDate = derived;
        isExpiryDerived = true;
        final baseSource = apiStartDate != null ? 'start date' : 'created date';
        final durationText =
            (customDurationDays != null && customDurationDays > 0)
                ? '$customDurationDays days'
                : SubscriptionPlanSpec.fromName(filterPlan)
                    .durationLabel
                    .toLowerCase();
        expiryDerivedTooltip =
            'Estimated from $baseSource (${SubscriptionDateHelper.formatShort(fallbackStartBase)}) + $durationText ($filterPlan)';
      }
    }

    final int effectiveRemainingDays = apiRemainingDays ??
        SubscriptionDateHelper.computeRemainingDays(
          status: resolvedStatus,
          expiryDate: effectiveExpiryDate,
          referenceDate: DateTime.now(),
        );

    return StudentSubscriptionUiData(
      plan: filterPlan,
      startDate: resolvedStatus == 'No Subscription' ? null : apiStartDate,
      expiryDate: effectiveExpiryDate,
      subscriptionStatus: resolvedStatus,
      remainingDays:
          isExpiryDerived && apiRemainingDays == null
              ? effectiveRemainingDays
              : remDays,
      paymentStatus: resolvedStatus == 'No Subscription' ? 'Pending' : 'Paid',
      renewalHistory: const [],
      isExpiryDerived: isExpiryDerived,
      expiryDerivedTooltip: expiryDerivedTooltip,
    );
  }

  /// Derives canonical Student Approval Status completely independent from Subscription Status.
  static String studentApprovalStatus(StudentModel student) {
    final acc = student.accountStatus.trim().toLowerCase();
    final st = student.status.trim().toLowerCase();
    if (acc == 'rejected' || (acc.isEmpty && st == 'rejected')) {
      return 'Rejected';
    }
    if (student.isApproved ||
        acc == 'approved' ||
        (acc.isEmpty && st == 'approved')) {
      return 'Approved';
    }
    return 'Pending';
  }

  /// Saves local UI subscription settings from Add/Edit Student dialog.
  void saveStudentSubscription({
    required StudentModel student,
    required String plan,
    DateTime? startDate,
    DateTime? expiryDate,
    String? statusOverride,
  }) {
    final cleanPlan = SubscriptionPlanSpec.normalizePlanName(plan);
    final resolvedStatus = statusOverride ??
        SubscriptionDateHelper.computeStatus(
          plan: cleanPlan,
          startDate: startDate,
          expiryDate: expiryDate,
          referenceDate: sampleReferenceDate,
        );
    final remDays = SubscriptionDateHelper.computeRemainingDays(
      status: resolvedStatus,
      expiryDate: expiryDate,
      referenceDate: sampleReferenceDate,
    );

    final history = <SubscriptionRenewalRecord>[
      if (resolvedStatus != 'No Subscription' &&
          startDate != null &&
          expiryDate != null)
        SubscriptionRenewalRecord(
          id: 'init-${DateTime.now().millisecondsSinceEpoch}',
          plan: cleanPlan,
          startDate: startDate,
          expiryDate: expiryDate,
          paymentStatus: 'Paid',
          renewalDate: startDate,
          status: resolvedStatus,
          amount: SubscriptionPlanSpec.fromName(cleanPlan).defaultAmount,
          paymentMethod: 'UPI',
          transactionReference:
              'WCA-NEW-${DateTime.now().millisecondsSinceEpoch % 10000}',
        ),
    ];

    final data = StudentSubscriptionUiData(
      plan: cleanPlan,
      startDate: resolvedStatus == 'No Subscription' ? null : startDate,
      expiryDate: resolvedStatus == 'No Subscription' ? null : expiryDate,
      subscriptionStatus: resolvedStatus,
      remainingDays: remDays,
      paymentStatus: resolvedStatus == 'No Subscription' ? 'Pending' : 'Paid',
      renewalHistory: history,
    );

    for (final key in _lookupKeysFor(student)) {
      _overridesByKey[key] = data;
    }
    notifyListeners();
  }

  /// Confirms a UI-only subscription renewal for [student], updates local state & history,
  /// and appends a confirmation notification.
  StudentSubscriptionUiData confirmRenewal({
    required StudentModel student,
    required String newPlan,
    required DateTime newStartDate,
    required DateTime newExpiryDate,
    required DateTime renewalDate,
    required double amount,
    required String paymentStatus,
    required String paymentMethod,
    required String transactionReference,
  }) {
    final existing = resolveForStudent(student);
    final wasExpired = existing.subscriptionStatus == 'Expired';
    final wasExpiringSoon = existing.subscriptionStatus == 'Expiring Soon';
    final wasNoSub = existing.subscriptionStatus == 'No Subscription';

    final String nextSubStatus = paymentStatus == 'Failed'
        ? (wasNoSub ? 'No Subscription' : existing.subscriptionStatus)
        : (paymentStatus == 'Pending'
            ? existing.subscriptionStatus
            : 'Active');

    final int remDays = SubscriptionDateHelper.computeRemainingDays(
      status: nextSubStatus,
      expiryDate: newExpiryDate,
      referenceDate: renewalDate.isBefore(newStartDate) ? newStartDate : renewalDate,
    );

    final newRecord = SubscriptionRenewalRecord(
      id: 'ren-${DateTime.now().millisecondsSinceEpoch}',
      plan: newPlan,
      startDate: newStartDate,
      expiryDate: newExpiryDate,
      paymentStatus: paymentStatus,
      renewalDate: renewalDate,
      status: paymentStatus == 'Paid' ? 'Active' : paymentStatus,
      amount: amount,
      paymentMethod: paymentMethod,
      transactionReference: transactionReference.trim().isEmpty
          ? 'WCA-REN-${DateTime.now().millisecondsSinceEpoch % 10000}'
          : transactionReference.trim(),
    );

    final updatedHistory = <SubscriptionRenewalRecord>[
      ...existing.renewalHistory,
      newRecord,
    ];

    final updated = StudentSubscriptionUiData(
      plan: paymentStatus == 'Failed' ? existing.plan : newPlan,
      startDate: paymentStatus == 'Failed' ? existing.startDate : newStartDate,
      expiryDate:
          paymentStatus == 'Failed' ? existing.expiryDate : newExpiryDate,
      subscriptionStatus: nextSubStatus,
      remainingDays: paymentStatus == 'Failed' ? existing.remainingDays : remDays,
      paymentStatus: paymentStatus,
      renewalHistory: updatedHistory,
    );

    for (final key in _lookupKeysFor(student)) {
      _overridesByKey[key] = updated;
    }

    if (paymentStatus == 'Paid') {
      if (wasExpired) {
        _expiredSubscriptionsCount =
            (_expiredSubscriptionsCount - 1).clamp(0, 99999);
        _activeSubscriptionsCount++;
      } else if (wasExpiringSoon) {
        _expiringSoonCount = (_expiringSoonCount - 1).clamp(0, 99999);
        _activeSubscriptionsCount++;
      } else if (wasNoSub) {
        _activeSubscriptionsCount++;
      }
      _notifications.insert(
        0,
        SubscriptionNotificationItem(
          id: 'notif-${DateTime.now().millisecondsSinceEpoch}',
          title: 'Subscription Renewed Successfully',
          studentName: student.name,
          studentEmail: student.email,
          message:
              '$newPlan subscription renewed (${SubscriptionDateHelper.formatShort(newStartDate)} – ${SubscriptionDateHelper.formatShort(newExpiryDate)}). Payment: Paid via $paymentMethod.',
          date: DateTime.now(),
          type: 'Renewed',
          isRead: false,
        ),
      );
    } else if (paymentStatus == 'Pending') {
      _pendingRenewalsCount++;
    }

    notifyListeners();
    return updated;
  }

  /// Mock Expiring Soon list for the Admin Dashboard Subscription Overview.
  List<ExpiringSoonStudentItem> getExpiringSoonStudents() {
    final List<StudentModel> candidates = [
      sampleStudents[1], // Rahul P
      StudentModel(
        id: 'dash_kavya',
        name: 'Dr. Kavya Nair',
        email: 'kavya.nair@whitecoat.edu',
        phone: '+91 98950 11442',
        qualification: 'BHMS',
        collegeName: 'Government Homeopathic Medical College, Trivandrum',
        course: 'AIAPGET',
        subscription: 'Quarterly',
        isApproved: true,
        accountStatus: 'Approved',
      ),
      StudentModel(
        id: 'dash_meera',
        name: 'Meera Krishnan',
        email: 'meera.k@whitecoat.edu',
        phone: '+91 94470 22331',
        qualification: 'BHMS',
        collegeName: 'ANSS Homeo Medical College',
        course: 'KPSC',
        subscription: 'Half Yearly',
        isApproved: true,
        accountStatus: 'Approved',
      ),
      StudentModel(
        id: 'dash_aditya',
        name: 'Aditya Verma',
        email: 'aditya.v@whitecoat.edu',
        phone: '+91 98110 77441',
        qualification: 'MD (Hom)',
        collegeName: 'Bakson Homeopathic Medical College',
        course: 'COMBO COURSE',
        subscription: 'Yearly',
        isApproved: true,
        accountStatus: 'Approved',
      ),
    ];

    // Seed clean expiring soon records if not overridden yet
    _overridesByKey.putIfAbsent(
      'dash_kavya',
      () => StudentSubscriptionUiData(
        plan: 'Quarterly',
        startDate: DateTime(2026, 9, 24),
        expiryDate: DateTime(2026, 12, 31),
        subscriptionStatus: 'Expiring Soon',
        remainingDays: 7,
      ),
    );
    _overridesByKey.putIfAbsent(
      'dash_meera',
      () => StudentSubscriptionUiData(
        plan: 'Half Yearly',
        startDate: DateTime(2026, 6, 25),
        expiryDate: DateTime(2026, 12, 25),
        subscriptionStatus: 'Expiring Soon',
        remainingDays: 1,
      ),
    );
    _overridesByKey.putIfAbsent(
      'dash_aditya',
      () => StudentSubscriptionUiData(
        plan: 'Yearly',
        startDate: DateTime(2025, 12, 29),
        expiryDate: DateTime(2026, 12, 29),
        subscriptionStatus: 'Expiring Soon',
        remainingDays: 5,
      ),
    );

    return candidates
        .map((s) {
          final ui = resolveForStudent(s);
          return ExpiringSoonStudentItem(
            student: s,
            plan: ui.plan,
            expiryDate: ui.expiryDate ?? sampleReferenceDate,
            remainingDays: ui.remainingDays,
          );
        })
        .where((item) => item.remainingDays <= 14)
        .toList()
      ..sort((a, b) => a.remainingDays.compareTo(b.remainingDays));
  }

  /// Distribution map for Subscription Overview chart (Quarterly / Half Yearly / Yearly).
  Map<String, int> get planDistribution => const {
        'Quarterly': 108,
        'Half Yearly': 74,
        'Yearly': 63,
      };

  void toggleNotificationRead(String id) {
    final idx = _notifications.indexWhere((n) => n.id == id);
    if (idx != -1) {
      _notifications[idx] =
          _notifications[idx].copyWith(isRead: !_notifications[idx].isRead);
      notifyListeners();
    }
  }

  void markAllNotificationsRead() {
    for (var i = 0; i < _notifications.length; i++) {
      _notifications[i] = _notifications[i].copyWith(isRead: true);
    }
    notifyListeners();
  }

  void sendReminderForNotification(String id) {
    final idx = _notifications.indexWhere((n) => n.id == id);
    if (idx != -1) {
      _notifications[idx] = _notifications[idx].copyWith(
        reminderSent: true,
        isRead: true,
      );
      notifyListeners();
    }
  }

  void addCustomReminderNotification({
    required String studentName,
    required String message,
    String type = 'Reminder',
    int? daysRemaining,
  }) {
    _notifications.insert(
      0,
      SubscriptionNotificationItem(
        id: 'notif-${DateTime.now().millisecondsSinceEpoch}',
        title: type == 'Reminder'
            ? (daysRemaining != null
                ? 'Upcoming Expiry Reminder — $daysRemaining Days Remaining'
                : 'Manual Expiry Reminder Sent')
            : 'Subscription Alert',
        studentName: studentName,
        message: message,
        date: DateTime.now(),
        type: type,
        daysRemaining: daysRemaining,
        isRead: false,
        reminderSent: true,
      ),
    );
    notifyListeners();
  }
}
