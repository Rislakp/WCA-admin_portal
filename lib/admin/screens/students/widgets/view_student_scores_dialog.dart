import 'package:flutter/material.dart';
import 'package:homeopathy/admin/theme/admin_colors.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../../../services/student_api_service.dart';
import '../model/student_model.dart';
import '../provider/student_provider.dart';
import '../subscription/subscription_ui_models.dart';
import '../utils/student_details_pdf_exporter.dart';
import 'renew_subscription_dialog.dart';
import 'student_row.dart';

/// Modal dialog that displays a student's attended exam performance and scores.
class ViewStudentScoresDialog extends StatefulWidget {
  final StudentModel student;
  final StudentProvider? studentProvider;
  final bool loadDetailsOnInit;
  final StudentSubscriptionUiData? subscriptionOverride;
  final Future<void> Function(StudentModel student, String courseNames)?
      onExport;

  const ViewStudentScoresDialog({
    super.key,
    required this.student,
    this.studentProvider,
    this.loadDetailsOnInit = true,
    this.subscriptionOverride,
    this.onExport,
  });

  /// Helper to show this dialog with appropriate responsive sizing
  static Future<void> show(
    BuildContext context,
    StudentModel student, {
    StudentProvider? studentProvider,
    bool loadDetailsOnInit = true,
    StudentSubscriptionUiData? subscriptionOverride,
  }) {
    return showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) => studentProvider == null
          ? ViewStudentScoresDialog(
              student: student,
              loadDetailsOnInit: loadDetailsOnInit,
              subscriptionOverride: subscriptionOverride,
            )
          : ChangeNotifierProvider.value(
              value: studentProvider,
              child: ViewStudentScoresDialog(
                student: student,
                studentProvider: studentProvider,
                loadDetailsOnInit: loadDetailsOnInit,
                subscriptionOverride: subscriptionOverride,
              ),
            ),
    );
  }

  @override
  State<ViewStudentScoresDialog> createState() =>
      _ViewStudentScoresDialogState();
}

class _ViewStudentScoresDialogState extends State<ViewStudentScoresDialog> {
  late StudentModel _student;
  bool _isLoadingDetails = false;
  bool _isExporting = false;

  @override
  void initState() {
    super.initState();
    _student = widget.student;
    if (widget.loadDetailsOnInit) {
      _loadFullDetails();
    }
  }

  Future<void> _handleExport(String courseNames) async {
    if (_isExporting) return;
    setState(() => _isExporting = true);
    try {
      if (widget.onExport != null) {
        await widget.onExport!(_student, courseNames);
      } else {
        final message = await StudentDetailsPdfExporter.exportStudentDetailsPdf(
          student: _student,
          courseNames: courseNames,
        );
        if (!mounted) return;
        final messenger = ScaffoldMessenger.maybeOf(context);
        messenger?.clearSnackBars();
        messenger?.showSnackBar(
          SnackBar(
            content: Text(
              message,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            backgroundColor: const Color(0xFF10B981),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (error) {
      if (!mounted) return;
      final messenger = ScaffoldMessenger.maybeOf(context);
      messenger?.clearSnackBars();
      messenger?.showSnackBar(
        SnackBar(
          content: Text(
            'Unable to export PDF: ${error.toString().replaceFirst('Exception: ', '')}',
          ),
          backgroundColor: const Color(0xFFEF4444),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isExporting = false);
      }
    }
  }

  Future<void> _loadFullDetails() async {
    if (_student.id.isEmpty) return;
    setState(() => _isLoadingDetails = true);
    try {
      final detailed = await StudentApiService().getStudentById(_student.id);
      if (mounted && detailed != null) {
        setState(() {
          _student = detailed;
          _isLoadingDetails = false;
        });
        return;
      }
    } catch (e) {
      debugPrint('[ViewStudentScoresDialog] Failed to load full details: $e');
    }
    if (mounted) {
      setState(() => _isLoadingDetails = false);
    }
  }

  StudentSubscriptionUiData? _localSubscriptionOverride;

  Future<void> _openRenewSubscriptionModal(
    StudentSubscriptionUiData currentSub,
  ) async {
    final updated = await RenewSubscriptionDialog.show(
      context,
      student: _student,
      currentSubscription: currentSub,
      onConfirmRenewalApi: widget.studentProvider == null
          ? null
          : ({
              required String plan,
              required String paymentStatus,
              required String paymentMethod,
              required String transactionRef,
              required DateTime renewalDate,
              required DateTime expiryDate,
            }) =>
              widget.studentProvider!.renewStudentSubscriptionViaApi(
                studentId: _student.id,
                plan: plan,
                paymentStatus: paymentStatus,
                paymentMethod: paymentMethod,
                transactionRef: transactionRef,
                renewalDate: renewalDate,
                expiryDate: expiryDate,
              ),
    );
    if (updated != null && mounted) {
      setState(() {
        _localSubscriptionOverride = updated;
      });
      final messenger = ScaffoldMessenger.maybeOf(context);
      messenger?.clearSnackBars();
      messenger?.showSnackBar(
        SnackBar(
          content: Text(
            'Subscription updated to ${updated.plan} (${updated.subscriptionStatus}).',
          ),
          backgroundColor: const Color(0xFF10B981),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final student = _student;
    final studentProvider = widget.studentProvider == null
        ? null
        : context.watch<StudentProvider>();
    final courseNames = studentProvider?.displayCoursesFor(student) ??
        (student.course.trim().isEmpty ? '—' : student.course.trim());
    final avatarColor = StudentRow.getAvatarBgColor(student.name);
    final exams = student.attendedExams;
    final examGroups = StudentDetailsPdfExporter.groupExamAttempts(exams);
    final screenWidth = MediaQuery.of(context).size.width;
    final isSmallScreen = screenWidth < 500;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 10,
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Container(
        width: MediaQuery.of(context).size.width < 650
            ? MediaQuery.of(context).size.width * 0.9
            : 600,
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.85,
        ),
        padding: EdgeInsets.all(isSmallScreen ? 16 : 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: avatarColor.withValues(alpha: 0.12),
                  child: Text(
                    student.avatarText,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: avatarColor,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${student.name} - Exam Scores',
                        style: TextStyle(
                          fontSize: isSmallScreen ? 16 : 18,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF111827),
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Enrolled Courses: $courseNames',
                        style: const TextStyle(
                          fontSize: 14,
                          color: Color(0xFF6B7280),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (student.collegeName != null && student.collegeName!.trim().isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          'College: ${student.collegeName!.trim()}',
                          style: const TextStyle(
                            fontSize: 13,
                            color: Color(0xFF6B7280),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(
                    Icons.close,
                    color: Color(0xFF9CA3AF),
                    size: 22,
                  ),
                  onPressed: () => Navigator.of(context).pop(),
                  tooltip: 'Close',
                  splashRadius: 20,
                ),
              ],
            ),

            const SizedBox(height: 16),
            const Divider(height: 1, color: Color(0xFFE5E7EB)),
            const SizedBox(height: 12),

            // Scrollable Body: Profile + Subscription Details + Exam Stats + Exam Scores + Renewal History
            Expanded(
              child: AnimatedBuilder(
                animation: SubscriptionUiStore.instance,
                builder: (context, _) {
                  final subUi =
                      _localSubscriptionOverride ??
                      widget.subscriptionOverride ??
                      SubscriptionUiStore.instance.resolveForStudent(_student);

                  return SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // 1. Existing Student Information card
                        _buildProfileInfoCard(_student, courseNames, isSmallScreen),
                        const SizedBox(height: 12),

                        // 2. New Subscription Details card
                        _buildSubscriptionDetailsCard(subUi, isSmallScreen),
                        const SizedBox(height: 12),

                        // 3. Existing Performance Summary Bar
                        if (exams.isNotEmpty ||
                            _student.stats.totalExamsAttended > 0) ...[
                          _buildStatsSummaryBar(isSmallScreen),
                          const SizedBox(height: 16),
                        ],

                        // 4. Existing Exam List or Empty State
                        if (_isLoadingDetails)
                          const Center(
                            child: Padding(
                              padding: EdgeInsets.all(32.0),
                              child: CircularProgressIndicator(
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  AppColors.primary,
                                ),
                              ),
                            ),
                          )
                        else if (exams.isEmpty)
                          _buildEmptyState()
                        else
                          ListView.separated(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: examGroups.length,
                            separatorBuilder: (context, index) =>
                                const SizedBox(height: 12),
                            itemBuilder: (context, index) {
                              final group = examGroups[index];
                              return _buildExamGroupCard(group, isSmallScreen);
                            },
                          ),

                        const SizedBox(height: 16),

                        // 5. Subscription Renewal History Section
                        _buildRenewalHistoryCard(subUi, isSmallScreen),
                      ],
                    ),
                  );
                },
              ),
            ),

            const SizedBox(height: 16),
            const Divider(height: 1, color: Color(0xFFE5E7EB)),
            const SizedBox(height: 16),

            // Footer / Export & Close Buttons
            Align(
              alignment: Alignment.centerRight,
              child: Wrap(
                alignment: WrapAlignment.end,
                spacing: 12,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: (_isLoadingDetails || _isExporting)
                        ? null
                        : () => _handleExport(courseNames),
                    icon: _isExporting
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                AppColors.primary,
                              ),
                            ),
                          )
                        : const Icon(Icons.picture_as_pdf_outlined, size: 18),
                    label: Text(
                      _isExporting ? 'Exporting...' : 'Export',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primary,
                      side: BorderSide(
                        color: AppColors.primary.withValues(alpha: 0.45),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                  ElevatedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      elevation: 0,
                    ),
                    child: const Text(
                      'Close',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Profile details card showing profile, college, course, subscription, and status
  Widget _buildProfileInfoCard(
    StudentModel student,
    String courseNames,
    bool isSmallScreen,
  ) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isSmallScreen ? 12 : 16,
        vertical: 10,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFFF9FAFB),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Wrap(
        spacing: 16,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (student.email.isNotEmpty)
            _buildInfoItem(Icons.email_outlined, 'Email', student.email),
          if (student.phone.isNotEmpty)
            _buildInfoItem(Icons.phone_outlined, 'Phone', student.phone),
          if (student.college.isNotEmpty)
            _buildInfoItem(
              Icons.account_balance_outlined,
              'College',
              student.college,
            ),
          if (student.qualification != null &&
              student.qualification!.trim().isNotEmpty)
            _buildInfoItem(
              Icons.school_outlined,
              'Qualification',
              student.qualification!.trim(),
            ),
          _buildInfoItem(
            Icons.menu_book_outlined,
            'Course',
            courseNames,
          ),
          _buildInfoItem(
            Icons.verified_user_outlined,
            'Approval Status',
            SubscriptionUiStore.studentApprovalStatus(student),
            statusColor:
                SubscriptionUiStore.studentApprovalStatus(student) == 'Approved'
                    ? const Color(0xFF047857)
                    : (SubscriptionUiStore.studentApprovalStatus(student) ==
                              'Rejected'
                          ? const Color(0xFFB91C1C)
                          : const Color(0xFFC2410C)),
          ),
        ],
      ),
    );
  }

  /// Dedicated Subscription Details card showing Plan, Duration, Dates,
  /// Status, Remaining Days, Progress Bar, and Renew Subscription button.
  Widget _buildSubscriptionDetailsCard(
    StudentSubscriptionUiData subUi,
    bool isSmallScreen,
  ) {
    final bool canRenew = subUi.subscriptionStatus == 'Active' ||
        subUi.subscriptionStatus == 'Expiring Soon' ||
        subUi.subscriptionStatus == 'Expired';

    final Color accentColor;
    switch (subUi.subscriptionStatus) {
      case 'Active':
        accentColor = const Color(0xFF10B981);
        break;
      case 'Expiring Soon':
        accentColor = const Color(0xFFF97316);
        break;
      case 'Expired':
        accentColor = const Color(0xFFEF4444);
        break;
      default:
        accentColor = const Color(0xFF9CA3AF);
        break;
    }

    return Container(
      key: const ValueKey('view_details_subscription_card'),
      padding: EdgeInsets.all(isSmallScreen ? 12 : 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE5E7EB)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 10,
                runSpacing: 6,
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: AppColors.primaryLight,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.workspace_premium_rounded,
                      color: AppColors.primary,
                      size: 18,
                    ),
                  ),
                  const Text(
                    'Subscription Details',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF111827),
                    ),
                  ),
                  WcaStatusBadge.subscription(subUi.subscriptionStatus),
                ],
              ),
              if (canRenew)
                ElevatedButton.icon(
                  onPressed: () => _openRenewSubscriptionModal(subUi),
                  icon: const Icon(Icons.autorenew_rounded, size: 17),
                  label: const Text(
                    'Renew Subscription',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(height: 1, color: Color(0xFFF1F5F9)),
          const SizedBox(height: 12),
          if (!subUi.hasSubscription) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFF9FAFB),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFE5E7EB)),
              ),
              child: const Wrap(
                spacing: 24,
                runSpacing: 10,
                children: [
                  _SubDetailMetric(label: 'Plan', value: 'No Subscription'),
                  _SubDetailMetric(label: 'Starting Date', value: '-'),
                  _SubDetailMetric(label: 'Expiry Date', value: '-'),
                  _SubDetailMetric(label: 'Status', value: 'No Subscription'),
                ],
              ),
            ),
          ] else ...[
            Wrap(
              spacing: 24,
              runSpacing: 10,
              children: [
                _SubDetailMetric(label: 'Subscription Plan', value: subUi.plan),
                _SubDetailMetric(
                  label: 'Subscription Duration',
                  value: subUi.durationLabel,
                ),
                _SubDetailMetric(
                  label: 'Starting Date',
                  value: SubscriptionDateHelper.formatLong(subUi.startDate),
                ),
                _SubDetailMetric(
                  label: 'Expiry Date',
                  value: SubscriptionDateHelper.formatLong(subUi.expiryDate),
                ),
                _SubDetailMetric(
                  label: 'Remaining Days',
                  value: '${subUi.remainingDays} Days',
                  valueColor: accentColor,
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Flexible(
                  child: Text(
                    'Subscription Validity Progress',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF4B5563),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${subUi.remainingDays} Days left',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: accentColor,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: subUi.validityProgress,
                minHeight: 8,
                backgroundColor: const Color(0xFFF3F4F6),
                valueColor: AlwaysStoppedAnimation<Color>(accentColor),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Subscription Renewal History table inside View Details modal.
  Widget _buildRenewalHistoryCard(
    StudentSubscriptionUiData subUi,
    bool isSmallScreen,
  ) {
    final history = subUi.renewalHistory;
    return Container(
      key: const ValueKey('view_details_renewal_history'),
      padding: EdgeInsets.all(isSmallScreen ? 12 : 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.history_rounded, size: 18, color: AppColors.primary),
              SizedBox(width: 8),
              Text(
                'Subscription Renewal History',
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF111827),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (history.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
              decoration: BoxDecoration(
                color: const Color(0xFFF9FAFB),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFF1F5F9)),
              ),
              child: const Column(
                children: [
                  Icon(
                    Icons.receipt_long_outlined,
                    size: 28,
                    color: Color(0xFF9CA3AF),
                  ),
                  SizedBox(height: 6),
                  Text(
                    'No renewal history recorded yet.',
                    style: TextStyle(
                      fontSize: 13,
                      color: Color(0xFF6B7280),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            )
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                headingRowHeight: 40,
                dataRowMinHeight: 44,
                dataRowMaxHeight: 50,
                horizontalMargin: 12,
                columnSpacing: 20,
                headingRowColor: WidgetStateProperty.all(
                  const Color(0xFFF9FAFB),
                ),
                columns: const [
                  DataColumn(
                    label: Text(
                      'Plan',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF4B5563),
                      ),
                    ),
                  ),
                  DataColumn(
                    label: Text(
                      'Starting Date',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF4B5563),
                      ),
                    ),
                  ),
                  DataColumn(
                    label: Text(
                      'Expiry Date',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF4B5563),
                      ),
                    ),
                  ),
                  DataColumn(
                    label: Text(
                      'Payment Status',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF4B5563),
                      ),
                    ),
                  ),
                  DataColumn(
                    label: Text(
                      'Renewal Date',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF4B5563),
                      ),
                    ),
                  ),
                  DataColumn(
                    label: Text(
                      'Status',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF4B5563),
                      ),
                    ),
                  ),
                ],
                rows: history.reversed.map((rec) {
                  return DataRow(
                    cells: [
                      DataCell(
                        Text(
                          rec.plan,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF111827),
                          ),
                        ),
                      ),
                      DataCell(
                        Text(
                          SubscriptionDateHelper.formatShort(rec.startDate),
                          style: const TextStyle(
                            fontSize: 13,
                            color: Color(0xFF4B5563),
                          ),
                        ),
                      ),
                      DataCell(
                        Text(
                          SubscriptionDateHelper.formatShort(rec.expiryDate),
                          style: const TextStyle(
                            fontSize: 13,
                            color: Color(0xFF4B5563),
                          ),
                        ),
                      ),
                      DataCell(
                        WcaStatusBadge.payment(rec.paymentStatus, compact: true),
                      ),
                      DataCell(
                        Text(
                          SubscriptionDateHelper.formatShort(rec.renewalDate),
                          style: const TextStyle(
                            fontSize: 13,
                            color: Color(0xFF4B5563),
                          ),
                        ),
                      ),
                      DataCell(
                        WcaStatusBadge.subscription(rec.status, compact: true),
                      ),
                    ],
                  );
                }).toList(),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildInfoItem(
    IconData icon,
    String label,
    String value, {
    Color? statusColor,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Icon(icon, size: 14, color: const Color(0xFF6B7280)),
        const SizedBox(width: 4),
        Text(
          '$label: ',
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Color(0xFF4B5563),
          ),
        ),
        Flexible(
          child: Text(
            value,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: statusColor ?? const Color(0xFF111827),
            ),
          ),
        ),
      ],
    );
  }

  /// Summary banner showing totals & averages
  Widget _buildStatsSummaryBar(bool isSmallScreen) {
    final totalExams = _student.attendedExams.isNotEmpty
        ? _student.attendedExams.length
        : _student.stats.totalExamsAttended;

    final passedCount = _student.attendedExams.isNotEmpty
        ? _student.attendedExams
              .where((e) => e.status.toLowerCase() == 'passed')
              .length
        : _student.stats.passedExams;

    final avgPercentage = _student.attendedExams.isNotEmpty
        ? (_student.attendedExams
                  .map((e) => e.percentage)
                  .reduce((a, b) => a + b) /
              totalExams)
        : _student.stats.averageScore;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isSmallScreen ? 12 : 16,
        vertical: 12,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFFF9FAFB),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildStatItem('Total Exams', '$totalExams', const Color(0xFF3B82F6)),
          Container(width: 1, height: 28, color: const Color(0xFFE5E7EB)),
          _buildStatItem('Passed', '$passedCount', const Color(0xFF10B981)),
          Container(width: 1, height: 28, color: const Color(0xFFE5E7EB)),
          _buildStatItem(
            'Avg Score',
            '${avgPercentage.toStringAsFixed(0)}%',
            avgPercentage >= 50
                ? const Color(0xFF10B981)
                : const Color(0xFFEF4444),
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem(String label, String value, Color valueColor) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: valueColor,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: Color(0xFF6B7280),
          ),
        ),
      ],
    );
  }

  /// Grouped exam card showing chronological attempts for a single exam
  Widget _buildExamGroupCard(ExamAttemptGroup group, bool isSmallScreen) {
    final attemptCountLabel =
        '${group.totalAttempts} ${group.totalAttempts == 1 ? 'Attempt' : 'Attempts'}';
    final showLatestBadge = group.totalAttempts > 1;

    return Container(
      padding: EdgeInsets.all(isSmallScreen ? 12 : 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE5E7EB)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Group Header: Exam Title + Total Attempts Pill
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  group.title,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF111827),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: AppColors.primary.withValues(alpha: 0.2),
                  ),
                ),
                child: Text(
                  attemptCountLabel,
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (int i = 0; i < group.attempts.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            _buildAttemptEntryCard(
              group.attempts[i],
              showLatestBadge: showLatestBadge,
              isSmallScreen: isSmallScreen,
            ),
          ],
        ],
      ),
    );
  }

  /// Individual chronological attempt inside a grouped exam card
  Widget _buildAttemptEntryCard(
    ExamAttemptEntry entry, {
    required bool showLatestBadge,
    required bool isSmallScreen,
  }) {
    final exam = entry.exam;
    final isPassed = exam.status.toLowerCase() == 'passed';
    final statusColor = isPassed
        ? const Color(0xFF10B981)
        : const Color(0xFFEF4444);
    final statusBgColor = isPassed
        ? const Color(0xFFECFDF5)
        : const Color(0xFFFEF2F2);

    final computed = ComputedStudentExamMetrics.fromExam(exam);
    final int totalNegativeMarks = computed.totalNegativeMarks;
    final int finalScoreInt = computed.finalScoreInt;
    final double adjustedPct = computed.adjustedPercentage;

    final pctProgress = (adjustedPct / 100).clamp(0.0, 1.0);
    final highlightLatest = showLatestBadge && entry.isLatest;

    return Container(
      padding: EdgeInsets.all(isSmallScreen ? 10 : 12),
      decoration: BoxDecoration(
        color: highlightLatest
            ? AppColors.primary.withValues(alpha: 0.03)
            : const Color(0xFFF9FAFB),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: highlightLatest
              ? AppColors.primary.withValues(alpha: 0.25)
              : const Color(0xFFE5E7EB),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top Row: Attempt Badge + Latest Badge + Timestamp + Status Chip
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: highlightLatest
                            ? AppColors.primary.withValues(alpha: 0.12)
                            : const Color(0xFFE5E7EB),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        'Attempt ${entry.attemptNumber}',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: highlightLatest
                              ? AppColors.primary
                              : const Color(0xFF374151),
                        ),
                      ),
                    ),
                    if (highlightLatest)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFDBEAFE),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text(
                          'Latest',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF1D4ED8),
                          ),
                        ),
                      ),
                    if (exam.submittedAt != null)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.schedule,
                            size: 13,
                            color: Color(0xFF6B7280),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            DateFormat(
                              'MMM dd, yyyy • hh:mm a',
                            ).format(exam.submittedAt!.toLocal()),
                            style: const TextStyle(
                              fontSize: 13,
                              color: Color(0xFF6B7280),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              // Status Badge
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: statusBgColor,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: statusColor.withValues(alpha: 0.3)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: statusColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      exam.status,
                      style: TextStyle(
                        color: statusColor,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          // Score and Percentage Display
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              RichText(
                text: TextSpan(
                  text: 'Score: ',
                  style: const TextStyle(
                    fontSize: 15,
                    color: Color(0xFF6B7280),
                    fontWeight: FontWeight.w500,
                  ),
                  children: [
                    TextSpan(
                      text: '$finalScoreInt',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF111827),
                      ),
                    ),
                    TextSpan(
                      text:
                          ' / ${exam.totalMarks % 1 == 0 ? exam.totalMarks.toInt() : exam.totalMarks}',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF6B7280),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFF3F4F6),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '${adjustedPct.toStringAsFixed(1)}%',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: isPassed
                        ? const Color(0xFF047857)
                        : const Color(0xFFB91C1C),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 8),

          // Visual Progress Bar
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: pctProgress,
              minHeight: 6,
              backgroundColor: const Color(0xFFE5E7EB),
              valueColor: AlwaysStoppedAnimation<Color>(statusColor),
            ),
          ),

          // Detailed counters if available
          if (exam.totalAttempted > 0 ||
              exam.totalCorrect > 0 ||
              exam.totalWrong > 0) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 12,
              runSpacing: 6,
              children: [
                if (exam.totalAttempted > 0)
                  _buildSubMetric(
                    'Attempted',
                    '${exam.totalAttempted}',
                    const Color(0xFF4B5563),
                  ),
                if (exam.totalCorrect > 0)
                  _buildSubMetric(
                    'Correct',
                    '${exam.totalCorrect}',
                    const Color(0xFF10B981),
                  ),
                if (exam.totalWrong > 0)
                  _buildSubMetric(
                    'Wrong',
                    '${exam.totalWrong}',
                    const Color(0xFFEF4444),
                  ),
                if (totalNegativeMarks > 0)
                  _buildSubMetric(
                    'Penalty',
                    '-$totalNegativeMarks',
                    const Color(0xFFF97316),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSubMetric(String label, String value, Color color) {
    return Text(
      '$label: $value',
      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: color),
    );
  }

  /// Empty state when student has not attended any exams yet
  Widget _buildEmptyState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
      decoration: BoxDecoration(
        color: const Color(0xFFF9FAFB),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.assignment_late_outlined,
              size: 36,
              color: Color(0xFF9CA3AF),
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'No exams attended yet.',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: Color(0xFF374151),
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'This student has not submitted any exam or test attempts.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, color: Color(0xFF6B7280)),
          ),
        ],
      ),
    );
  }
}

class _SubDetailMetric extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;

  const _SubDetailMetric({
    required this.label,
    required this.value,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 11.5,
            color: Color(0xFF6B7280),
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            fontSize: 13.5,
            color: valueColor ?? const Color(0xFF111827),
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}
