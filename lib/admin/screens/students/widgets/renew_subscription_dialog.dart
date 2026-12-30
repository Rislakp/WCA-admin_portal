import 'package:flutter/material.dart';
import 'package:homeopathy/admin/theme/admin_colors.dart';
import '../model/student_model.dart';
import '../subscription/subscription_ui_models.dart';

typedef RenewSubscriptionApiCallback = Future<void> Function({
  required String plan,
  required String paymentStatus,
  required String paymentMethod,
  required String transactionRef,
  required DateTime renewalDate,
  required DateTime expiryDate,
});

/// UI modal for subscription renewal across pre-expiry,
/// post-expiry, and payment status workflows, with optional backend persistence callback.
class RenewSubscriptionDialog extends StatefulWidget {
  final StudentModel student;
  final StudentSubscriptionUiData currentSubscription;
  final DateTime? initialRenewalDate;
  final RenewSubscriptionApiCallback? onConfirmRenewalApi;

  const RenewSubscriptionDialog({
    super.key,
    required this.student,
    required this.currentSubscription,
    this.initialRenewalDate,
    this.onConfirmRenewalApi,
  });

  static Future<StudentSubscriptionUiData?> show(
    BuildContext context, {
    required StudentModel student,
    required StudentSubscriptionUiData currentSubscription,
    DateTime? initialRenewalDate,
    RenewSubscriptionApiCallback? onConfirmRenewalApi,
  }) {
    return showDialog<StudentSubscriptionUiData>(
      context: context,
      builder: (_) => RenewSubscriptionDialog(
        student: student,
        currentSubscription: currentSubscription,
        initialRenewalDate: initialRenewalDate,
        onConfirmRenewalApi: onConfirmRenewalApi,
      ),
    );
  }

  @override
  State<RenewSubscriptionDialog> createState() =>
      _RenewSubscriptionDialogState();
}

class _RenewSubscriptionDialogState extends State<RenewSubscriptionDialog> {
  late String _selectedPlan;
  late DateTime _renewalDate;
  late DateTime _newStartDate;
  late DateTime _newExpiryDate;
  late bool _isBeforeExpiry;

  late TextEditingController _amountController;
  late TextEditingController _txnRefController;
  String _paymentStatus = 'Paid';
  String _paymentMethod = 'UPI';
  bool _isConfirmed = false;

  static const List<String> _paymentStatuses = ['Paid', 'Pending', 'Failed'];
  static const List<String> _paymentMethods = [
    'UPI',
    'Credit / Debit Card',
    'NetBanking',
    'Bank Transfer',
  ];

  @override
  void initState() {
    super.initState();
    final curPlan = widget.currentSubscription.plan;
    _selectedPlan =
        SubscriptionPlanSpec.selectableRenewalPlans.contains(curPlan)
            ? curPlan
            : 'Yearly';

    final curExpiry = widget.currentSubscription.expiryDate;
    if (widget.initialRenewalDate != null) {
      _renewalDate = SubscriptionDateHelper.dateOnly(widget.initialRenewalDate!);
    } else if (curExpiry != null &&
        widget.currentSubscription.subscriptionStatus == 'Expired') {
      _renewalDate = SubscriptionDateHelper.dateOnly(curExpiry)
          .add(const Duration(days: 4));
    } else if (curExpiry != null &&
        widget.currentSubscription.subscriptionStatus == 'Active') {
      _renewalDate = SubscriptionDateHelper.dateOnly(curExpiry)
          .subtract(const Duration(days: 4));
    } else {
      _renewalDate = SubscriptionUiStore.sampleReferenceDate;
    }

    final spec = SubscriptionPlanSpec.fromName(_selectedPlan);
    _amountController = TextEditingController(
      text: spec.defaultAmount.toStringAsFixed(0),
    );
    _txnRefController = TextEditingController(
      text: 'WCA-REN-${DateTime.now().millisecondsSinceEpoch % 100000}',
    );

    _recalculateDates();
  }

  @override
  void dispose() {
    _amountController.dispose();
    _txnRefController.dispose();
    super.dispose();
  }

  void _recalculateDates() {
    final calc = SubscriptionDateHelper.calculateRenewalDates(
      currentExpiry: widget.currentSubscription.expiryDate,
      renewalDate: _renewalDate,
      newPlanName: _selectedPlan,
    );
    _newStartDate = calc.startDate;
    _newExpiryDate = calc.expiryDate;
    _isBeforeExpiry = calc.isBeforeExpiry;
  }

  void _selectPlan(String plan) {
    final spec = SubscriptionPlanSpec.fromName(plan);
    setState(() {
      _selectedPlan = plan;
      _amountController.text = spec.defaultAmount.toStringAsFixed(0);
      _recalculateDates();
    });
  }

  Future<void> _pickRenewalDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _renewalDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      helpText: 'Select Renewal Date',
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: AppColors.primary,
              onPrimary: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() {
        _renewalDate = SubscriptionDateHelper.dateOnly(picked);
        _recalculateDates();
      });
    }
  }

  Future<void> _pickNewStartDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _newStartDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      helpText: 'Select New Starting Date',
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: AppColors.primary,
              onPrimary: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() {
        _newStartDate = SubscriptionDateHelper.dateOnly(picked);
        _newExpiryDate = SubscriptionDateHelper.calculateExpiryDate(
              _newStartDate,
              _selectedPlan,
            ) ??
            _newStartDate;
      });
    }
  }

  Future<void> _confirmRenewal() async {
    final parsedAmount = double.tryParse(_amountController.text.trim()) ??
        SubscriptionPlanSpec.fromName(_selectedPlan).defaultAmount;
    final txnRef = _txnRefController.text.trim();

    if (widget.onConfirmRenewalApi != null &&
        widget.student.id.trim().isNotEmpty &&
        !widget.student.id.startsWith('sample_') &&
        !widget.student.id.startsWith('dash_')) {
      try {
        await widget.onConfirmRenewalApi!(
          plan: _selectedPlan,
          paymentStatus: _paymentStatus,
          paymentMethod: _paymentMethod,
          transactionRef: txnRef,
          renewalDate: _renewalDate,
          expiryDate: _newExpiryDate,
        );
      } catch (e) {
        debugPrint('[RenewSubscriptionDialog] API renew sync notice: $e');
      }
    }

    final updated = SubscriptionUiStore.instance.confirmRenewal(
      student: widget.student,
      newPlan: _selectedPlan,
      newStartDate: _newStartDate,
      newExpiryDate: _newExpiryDate,
      renewalDate: _renewalDate,
      amount: parsedAmount,
      paymentStatus: _paymentStatus,
      paymentMethod: _paymentMethod,
      transactionReference: txnRef,
    );

    if (!mounted) return;
    setState(() => _isConfirmed = true);
    Future.delayed(const Duration(milliseconds: 550), () {
      if (mounted) {
        Navigator.of(context).pop(updated);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final height = MediaQuery.of(context).size.height;
    final isSmall = width < 560;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: width < 780 ? width * 0.94 : 740,
          maxHeight: height * 0.9,
        ),
        child: Padding(
          padding: EdgeInsets.all(isSmall ? 16 : 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Modal Header
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.primaryLight,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.autorenew_rounded,
                      color: AppColors.primary,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Renew Subscription',
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF111827),
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Configure renewal plan, validity dates, and payment summary (UI Preview)',
                          style: TextStyle(
                            fontSize: 13,
                            color: Color(0xFF6B7280),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close, color: Color(0xFF9CA3AF)),
                    splashRadius: 20,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const Divider(height: 1, color: Color(0xFFE5E7EB)),

              if (_isConfirmed) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE6FDF4),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: const Color(0xFF10B981).withValues(alpha: 0.4),
                    ),
                  ),
                  child: const Row(
                    children: [
                      Icon(
                        Icons.check_circle_rounded,
                        color: Color(0xFF047857),
                        size: 20,
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Renewal confirmed! Local subscription record and history updated.',
                          style: TextStyle(
                            color: Color(0xFF047857),
                            fontWeight: FontWeight.w600,
                            fontSize: 13.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 14),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Section A: Student Information
                      _buildSectionCard(
                        title: 'A. Student Information',
                        icon: Icons.person_outline_rounded,
                        child: _buildKeyValueWrap([
                          ('Student Name', widget.student.name),
                          (
                            'Email',
                            widget.student.email.isNotEmpty
                                ? widget.student.email
                                : '—',
                          ),
                          (
                            'College',
                            widget.student.college.isNotEmpty
                                ? widget.student.college
                                : '—',
                          ),
                          (
                            'Current Plan',
                            widget.currentSubscription.hasSubscription
                                ? widget.currentSubscription.plan
                                : 'No Subscription',
                          ),
                        ]),
                      ),
                      const SizedBox(height: 12),

                      // Section B: Current Subscription
                      _buildSectionCard(
                        title: 'B. Current Subscription',
                        icon: Icons.card_membership_outlined,
                        trailing: WcaStatusBadge.subscription(
                          widget.currentSubscription.subscriptionStatus,
                          compact: true,
                        ),
                        child: _buildKeyValueWrap([
                          (
                            'Current Plan',
                            widget.currentSubscription.hasSubscription
                                ? widget.currentSubscription.plan
                                : 'No Subscription',
                          ),
                          (
                            'Current Starting Date',
                            SubscriptionDateHelper.formatLong(
                              widget.currentSubscription.startDate,
                            ),
                          ),
                          (
                            'Current Expiry Date',
                            SubscriptionDateHelper.formatLong(
                              widget.currentSubscription.expiryDate,
                            ),
                          ),
                          (
                            'Status',
                            widget.currentSubscription.subscriptionStatus,
                          ),
                        ]),
                      ),
                      const SizedBox(height: 12),

                      // Section C: Select New Plan
                      _buildSectionCard(
                        title: 'C. Select New Plan',
                        icon: Icons.workspace_premium_outlined,
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final narrow = constraints.maxWidth < 460;
                            final cards = SubscriptionPlanSpec
                                .selectableRenewalPlans
                                .map((planName) {
                              final spec =
                                  SubscriptionPlanSpec.fromName(planName);
                              final selected = _selectedPlan == planName;
                              return InkWell(
                                onTap: () => _selectPlan(planName),
                                borderRadius: BorderRadius.circular(10),
                                child: Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: selected
                                        ? AppColors.primaryLight
                                        : Colors.white,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: selected
                                          ? AppColors.primary
                                          : const Color(0xFFE5E7EB),
                                      width: selected ? 1.6 : 1,
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Expanded(
                                            child: Text(
                                              spec.name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 14.5,
                                                fontWeight: FontWeight.bold,
                                                color: selected
                                                    ? AppColors.primary
                                                    : const Color(0xFF111827),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Icon(
                                            selected
                                                ? Icons.check_circle_rounded
                                                : Icons.radio_button_unchecked,
                                            size: 18,
                                            color: selected
                                                ? AppColors.primary
                                                : const Color(0xFF9CA3AF),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        spec.durationLabel,
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          color: Color(0xFF6B7280),
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        '₹${spec.defaultAmount.toStringAsFixed(0)}',
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                          color: selected
                                              ? AppColors.primaryDark
                                              : const Color(0xFF111827),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }).toList();

                            if (narrow) {
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  cards[0],
                                  const SizedBox(height: 8),
                                  cards[1],
                                  const SizedBox(height: 8),
                                  cards[2],
                                ],
                              );
                            }

                            return Row(
                              children: [
                                Expanded(child: cards[0]),
                                const SizedBox(width: 10),
                                Expanded(child: cards[1]),
                                const SizedBox(width: 10),
                                Expanded(child: cards[2]),
                              ],
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Section D: Renewal Dates
                      _buildSectionCard(
                        title: 'D. Renewal Dates',
                        icon: Icons.event_available_outlined,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: _isBeforeExpiry
                                    ? const Color(0xFFE6FDF4)
                                    : const Color(0xFFFFF7ED),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.info_outline_rounded,
                                    size: 15,
                                    color: _isBeforeExpiry
                                        ? const Color(0xFF047857)
                                        : const Color(0xFFC2410C),
                                  ),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      _isBeforeExpiry
                                          ? 'Renewal before expiry: New start begins day after current expiry.'
                                          : 'Renewal after expiry: New start begins immediately on renewal date.',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: _isBeforeExpiry
                                            ? const Color(0xFF047857)
                                            : const Color(0xFFC2410C),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                            LayoutBuilder(
                              builder: (context, constraints) {
                                final narrow = constraints.maxWidth < 460;
                                final items = [
                                  _buildDateBox(
                                    label: 'Renewal Date',
                                    value: SubscriptionDateHelper.formatLong(
                                      _renewalDate,
                                    ),
                                    onTap: _pickRenewalDate,
                                  ),
                                  _buildDateBox(
                                    label: 'New Starting Date',
                                    value: SubscriptionDateHelper.formatLong(
                                      _newStartDate,
                                    ),
                                    onTap: _pickNewStartDate,
                                  ),
                                  _buildDateBox(
                                    label: 'New Expiry Date',
                                    value: SubscriptionDateHelper.formatLong(
                                      _newExpiryDate,
                                    ),
                                    onTap: null,
                                  ),
                                ];
                                if (narrow) {
                                  return Column(
                                    children: [
                                      items[0],
                                      const SizedBox(height: 8),
                                      items[1],
                                      const SizedBox(height: 8),
                                      items[2],
                                    ],
                                  );
                                }
                                return Row(
                                  children: [
                                    Expanded(child: items[0]),
                                    const SizedBox(width: 10),
                                    Expanded(child: items[1]),
                                    const SizedBox(width: 10),
                                    Expanded(child: items[2]),
                                  ],
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Section E: Payment Information
                      _buildSectionCard(
                        title: 'E. Payment Information',
                        icon: Icons.payments_outlined,
                        trailing: WcaStatusBadge.payment(
                          _paymentStatus,
                          compact: true,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            LayoutBuilder(
                              builder: (context, constraints) {
                                final narrow = constraints.maxWidth < 460;
                                final amountField = _buildInputField(
                                  label: 'Plan Amount (₹)',
                                  controller: _amountController,
                                  keyboardType: TextInputType.number,
                                );
                                final statusField = Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Payment Status',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFF4B5563),
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    DropdownButtonFormField<String>(
                                      initialValue: _paymentStatus,
                                      isExpanded: true,
                                      decoration: _boxInputDecoration(),
                                      items: _paymentStatuses
                                          .map(
                                            (s) => DropdownMenuItem(
                                              value: s,
                                              child: Text(s),
                                            ),
                                          )
                                          .toList(),
                                      onChanged: (v) {
                                        if (v != null) {
                                          setState(() => _paymentStatus = v);
                                        }
                                      },
                                    ),
                                  ],
                                );
                                if (narrow) {
                                  return Column(
                                    children: [
                                      amountField,
                                      const SizedBox(height: 10),
                                      statusField,
                                    ],
                                  );
                                }
                                return Row(
                                  children: [
                                    Expanded(child: amountField),
                                    const SizedBox(width: 12),
                                    Expanded(child: statusField),
                                  ],
                                );
                              },
                            ),
                            const SizedBox(height: 12),
                            LayoutBuilder(
                              builder: (context, constraints) {
                                final narrow = constraints.maxWidth < 460;
                                final methodField = Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Payment Method',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFF4B5563),
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    DropdownButtonFormField<String>(
                                      initialValue: _paymentMethod,
                                      isExpanded: true,
                                      decoration: _boxInputDecoration(),
                                      items: _paymentMethods
                                          .map(
                                            (m) => DropdownMenuItem(
                                              value: m,
                                              child: Text(m),
                                            ),
                                          )
                                          .toList(),
                                      onChanged: (v) {
                                        if (v != null) {
                                          setState(() => _paymentMethod = v);
                                        }
                                      },
                                    ),
                                  ],
                                );
                                final refField = _buildInputField(
                                  label: 'Transaction Reference',
                                  controller: _txnRefController,
                                );
                                if (narrow) {
                                  return Column(
                                    children: [
                                      methodField,
                                      const SizedBox(height: 10),
                                      refField,
                                    ],
                                  );
                                }
                                return Row(
                                  children: [
                                    Expanded(child: methodField),
                                    const SizedBox(width: 12),
                                    Expanded(child: refField),
                                  ],
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 14),
              const Divider(height: 1, color: Color(0xFFE5E7EB)),
              const SizedBox(height: 14),

              // Modal Actions
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 12,
                runSpacing: 8,
                children: [
                  OutlinedButton(
                    onPressed:
                        _isConfirmed ? null : () => Navigator.of(context).pop(),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF374151),
                      side: const BorderSide(color: Color(0xFFD1D5DB)),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: const Text(
                      'Cancel',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  ElevatedButton.icon(
                    onPressed: _isConfirmed ? null : _confirmRenewal,
                    icon: const Icon(Icons.check_circle_outline_rounded, size: 18),
                    label: const Text(
                      'Confirm Renewal',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 22,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      elevation: 0,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionCard({
    required String title,
    required IconData icon,
    required Widget child,
    Widget? trailing,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF9FAFB),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 17, color: AppColors.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF111827),
                  ),
                ),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }

  Widget _buildKeyValueWrap(List<(String, String)> pairs) {
    return Wrap(
      spacing: 24,
      runSpacing: 8,
      children: pairs.map((pair) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              pair.$1,
              style: const TextStyle(
                fontSize: 11.5,
                color: Color(0xFF6B7280),
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              pair.$2,
              style: const TextStyle(
                fontSize: 13.5,
                color: Color(0xFF111827),
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        );
      }).toList(),
    );
  }

  Widget _buildDateBox({
    required String label,
    required String value,
    VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: onTap != null
                ? AppColors.primaryBorder
                : const Color(0xFFE5E7EB),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: Color(0xFF6B7280),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (onTap != null) ...[
                  const SizedBox(width: 4),
                  const Icon(
                    Icons.calendar_today_outlined,
                    size: 14,
                    color: AppColors.primary,
                  ),
                ],
              ],
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: Color(0xFF111827),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInputField({
    required String label,
    required TextEditingController controller,
    TextInputType? keyboardType,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: Color(0xFF4B5563),
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          decoration: _boxInputDecoration(),
          style: const TextStyle(fontSize: 13.5, color: Color(0xFF111827)),
        ),
      ],
    );
  }

  InputDecoration _boxInputDecoration() {
    return InputDecoration(
      filled: true,
      fillColor: Colors.white,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
      ),
    );
  }
}
