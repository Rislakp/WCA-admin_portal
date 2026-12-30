import 'dart:async';
import 'package:flutter/material.dart';
import 'package:homeopathy/admin/providers/admin_notification_provider.dart';
import 'package:homeopathy/admin/screens/queries/model/pending_query_models.dart';
import 'package:homeopathy/admin/screens/queries/provider/queries_provider.dart';
import 'package:homeopathy/admin/screens/students/model/student_model.dart';
import 'package:homeopathy/admin/screens/students/provider/student_provider.dart';
import 'package:homeopathy/admin/screens/students/subscription/subscription_ui_models.dart';
import 'package:homeopathy/admin/screens/students/widgets/add_edit_student_dialog.dart';
import 'package:homeopathy/admin/theme/admin_colors.dart';
import 'package:homeopathy/admin/widgets/common/admin_pagination.dart';
import 'package:homeopathy/admin/widgets/common/app_shimmer.dart';
import 'package:homeopathy/services/student_api_service.dart';
import 'package:provider/provider.dart';

/// Displays paginated pending student queries backed by
/// `GET /api/admin/queries/students`, preserving the existing
/// [AddEditStudentDialog] Edit/Approval flow.
class QueriesScreen extends StatelessWidget {
  final QueriesProvider? queriesProvider;
  final StudentProvider? studentProvider;
  final StudentApiService? apiService;

  const QueriesScreen({
    super.key,
    this.queriesProvider,
    this.studentProvider,
    this.apiService,
  });

  QueriesProvider? _maybeAncestorQueriesProvider(BuildContext context) {
    try {
      return Provider.of<QueriesProvider>(context, listen: false);
    } on ProviderNotFoundException {
      return null;
    }
  }

  StudentProvider? _maybeAncestorStudentProvider(BuildContext context) {
    try {
      return Provider.of<StudentProvider>(context, listen: false);
    } on ProviderNotFoundException {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final existingQueriesProvider =
        queriesProvider ?? _maybeAncestorQueriesProvider(context);
    final existingStudentProvider =
        studentProvider ?? _maybeAncestorStudentProvider(context);

    if (existingQueriesProvider != null) {
      return ChangeNotifierProvider<QueriesProvider>.value(
        value: existingQueriesProvider,
        child: _QueriesView(externalStudentProvider: existingStudentProvider),
      );
    }

    return ChangeNotifierProvider<QueriesProvider>(
      create: (_) => QueriesProvider(apiService: apiService),
      child: _QueriesView(externalStudentProvider: existingStudentProvider),
    );
  }
}

class _QueriesView extends StatefulWidget {
  final StudentProvider? externalStudentProvider;

  const _QueriesView({this.externalStudentProvider});

  @override
  State<_QueriesView> createState() => _QueriesViewState();
}

class _QueriesViewState extends State<_QueriesView> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final queriesProvider = context.read<QueriesProvider>();
      widget.externalStudentProvider?.loadCourseOptions();
      if (!queriesProvider.hasLoaded && !queriesProvider.isLoading) {
        queriesProvider.loadQueries(page: 1);
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  AdminNotificationProvider? _maybeNotificationProvider(BuildContext context) {
    try {
      return Provider.of<AdminNotificationProvider>(context, listen: false);
    } on ProviderNotFoundException {
      return null;
    }
  }

  Future<void> _showEditStudentDialog(
    BuildContext context,
    QueriesProvider queriesProvider,
    PendingQueryStudentItem item,
  ) async {
    StudentModel prefilled;
    try {
      prefilled = await queriesProvider.hydrateStudentForEdit(item);
    } on UnauthorizedException catch (err) {
      if (!context.mounted) return;
      _showErrorSnackBar(context, err.message);
      return;
    } on ForbiddenException catch (err) {
      if (!context.mounted) return;
      _showErrorSnackBar(context, err.message);
      return;
    }
    if (!mounted) return;

    final StudentProvider? dialogStudentProvider = widget.externalStudentProvider;
    final StudentModel? result = await showDialog<StudentModel>(
      context: this.context,
      barrierDismissible: false,
      builder: (dialogContext) {
        final dialog = AddEditStudentDialog(
          student: prefilled,
          studentProvider: dialogStudentProvider,
        );
        if (dialogStudentProvider != null) {
          return ChangeNotifierProvider<StudentProvider>.value(
            value: dialogStudentProvider,
            child: dialog,
          );
        }
        return dialog;
      },
    );

    if (result != null && mounted) {
      try {
        await queriesProvider.saveEditedStudent(
          original: item,
          updated: result,
        );
        if (!mounted) return;

        // Sync shared header bell/unread count and optional external StudentProvider
        final notifProvider = _maybeNotificationProvider(this.context);
        if (notifProvider != null) {
          unawaited(notifProvider.loadNotifications(showLoading: false));
        }
        if (widget.externalStudentProvider != null) {
          unawaited(widget.externalStudentProvider!.refresh());
        }

        ScaffoldMessenger.of(this.context).clearSnackBars();
        ScaffoldMessenger.of(this.context).showSnackBar(
          SnackBar(
            content: Text('Student "${result.name}" updated successfully.'),
            backgroundColor: AppColors.primary,
            behavior: SnackBarBehavior.floating,
          ),
        );
      } catch (error) {
        if (!mounted) return;
        _showErrorSnackBar(
          this.context,
          'Failed to update student: ${error.toString().replaceAll('Exception: ', '')}',
        );
      }
    }
  }

  void _showErrorSnackBar(BuildContext context, String message) {
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: const Color(0xFFEF4444),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final queriesProvider = context.watch<QueriesProvider>();
    final width = MediaQuery.sizeOf(context).width;
    final bool isMobile = width < 760;

    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.all(isMobile ? 14.0 : 24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildHeaderCard(
                context: context,
                provider: queriesProvider,
                isMobile: isMobile,
              ),
              SizedBox(height: isMobile ? 12 : 16),
              if ((queriesProvider.isLoading &&
                      queriesProvider.items.isNotEmpty) ||
                  queriesProvider.isSubmitting)
                const Padding(
                  padding: EdgeInsets.only(bottom: 10),
                  child: LinearProgressIndicator(
                    backgroundColor: AppColors.primaryLight,
                    valueColor: AlwaysStoppedAnimation<Color>(AppColors.primary),
                    minHeight: 3,
                  ),
                ),
              Expanded(
                child: _buildBody(
                  context: context,
                  provider: queriesProvider,
                  isMobile: isMobile,
                ),
              ),
              if (!queriesProvider.isLoading &&
                  queriesProvider.errorMessage == null &&
                  (queriesProvider.items.isNotEmpty ||
                      queriesProvider.filteredTotal > 0)) ...[
                const SizedBox(height: 14),
                AdminPagination(
                  currentPage: queriesProvider.page,
                  totalPages: queriesProvider.totalPages,
                  totalRows: queriesProvider.filteredTotal,
                  rowsPerPage: queriesProvider.limit,
                  onPageChanged: (nextPage) =>
                      queriesProvider.goToPage(nextPage),
                  onRowsPerPageChanged: (newLimit) =>
                      queriesProvider.setLimit(newLimit),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderCard({
    required BuildContext context,
    required QueriesProvider provider,
    required bool isMobile,
  }) {
    final hasActiveSearch = provider.searchQuery.trim().isNotEmpty;

    final countPill = Container(
      key: const ValueKey('queries_pending_count_pill'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.primaryLight,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.primaryBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.pending_actions_rounded,
            size: 16,
            color: AppColors.primary,
          ),
          const SizedBox(width: 6),
          Text(
            '${provider.pendingCount} Pending',
            style: const TextStyle(
              color: AppColors.primary,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );

    final searchField = SizedBox(
      height: 44,
      child: TextField(
        controller: _searchController,
        onChanged: (value) {
          provider.onSearchChanged(value);
          setState(() {});
        },
        style: const TextStyle(fontSize: 14.5, color: AppColors.textPrimary),
        decoration: InputDecoration(
          hintText: 'Search pending queries by name, email, phone, or college...',
          hintStyle: const TextStyle(color: AppColors.textLight, fontSize: 14),
          prefixIcon: const Icon(
            Icons.search_rounded,
            size: 20,
            color: AppColors.primary,
          ),
          suffixIcon: _searchController.text.isNotEmpty
              ? IconButton(
                  tooltip: 'Clear search',
                  icon: const Icon(
                    Icons.close_rounded,
                    size: 18,
                    color: AppColors.textMuted,
                  ),
                  onPressed: () {
                    _searchController.clear();
                    setState(() {});
                    provider.clearSearch();
                  },
                )
              : null,
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(horizontal: 14),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: AppColors.primaryBorder),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: AppColors.primaryBorder),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
          ),
        ),
      ),
    );

    final refreshButton = OutlinedButton.icon(
      onPressed: provider.isLoading ? null : () => provider.refresh(),
      icon: const Icon(Icons.refresh_rounded, size: 18),
      label: const Text('Refresh'),
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.primary,
        backgroundColor: Colors.white,
        side: const BorderSide(color: AppColors.primaryBorder),
        minimumSize: const Size(44, 44),
        tapTargetSize: MaterialTapTargetSize.padded,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
      ),
    );

    return Container(
      padding: EdgeInsets.all(isMobile ? 14 : 18),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBF7),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.primaryBorder),
        boxShadow: AppColors.softShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 10,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: AppColors.primaryLight,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.primaryBorder),
                    ),
                    child: const Icon(
                      Icons.mark_email_unread_outlined,
                      color: AppColors.primary,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Pending Student Queries',
                          style: TextStyle(
                            color: AppColors.primaryDark,
                            fontWeight: FontWeight.w800,
                            fontSize: 16.5,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Showing students awaiting account review and approval.',
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              countPill,
            ],
          ),
          const SizedBox(height: 14),
          if (isMobile) ...[
            searchField,
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                if (hasActiveSearch)
                  Expanded(
                    child: Text(
                      '${provider.filteredTotal} matching ${provider.filteredTotal == 1 ? 'result' : 'results'}',
                      key: const ValueKey('queries_filtered_total_label'),
                      style: const TextStyle(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w600,
                        fontSize: 12.5,
                      ),
                    ),
                  )
                else
                  const Spacer(),
                refreshButton,
              ],
            ),
          ] else ...[
            Row(
              children: [
                Expanded(child: searchField),
                const SizedBox(width: 12),
                refreshButton,
              ],
            ),
            if (hasActiveSearch) ...[
              const SizedBox(height: 8),
              Text(
                'Showing ${provider.filteredTotal} matching ${provider.filteredTotal == 1 ? 'result' : 'results'} out of ${provider.pendingCount} pending',
                key: const ValueKey('queries_filtered_total_label'),
                style: const TextStyle(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w600,
                  fontSize: 12.5,
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildBody({
    required BuildContext context,
    required QueriesProvider provider,
    required bool isMobile,
  }) {
    final items = provider.items;

    if (provider.isLoading && items.isEmpty) {
      return const AdminTableShimmer(
        columns: [
          'Student',
          'Course',
          'Subscription Plan',
          'Approval Status',
          'Actions',
        ],
        rowCount: 6,
      );
    }

    if (provider.errorMessage != null && items.isEmpty) {
      final String errorTitle = provider.isUnauthorized
          ? 'Session Expired'
          : (provider.isForbidden
              ? 'Access Denied'
              : 'Unable to Load Pending Queries');

      return Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 460),
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.primaryBorder),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                provider.isUnauthorized || provider.isForbidden
                    ? Icons.lock_outline_rounded
                    : Icons.error_outline_rounded,
                size: 44,
                color: const Color(0xFFEF4444),
              ),
              const SizedBox(height: 12),
              Text(
                errorTitle,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                provider.errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13.5,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: () => provider.refresh(),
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
      );
    }

    if (items.isEmpty) {
      final trimmedQuery = provider.searchQuery.trim();
      return Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 460),
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
            color: const Color(0xFFFFFBF7),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.primaryBorder),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.primaryLight,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check_circle_outline_rounded,
                  size: 36,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'No Pending Queries',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primaryDark,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                trimmedQuery.isNotEmpty
                    ? 'No pending students match "$trimmedQuery".'
                    : 'All student accounts have been reviewed.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13.5,
                  color: AppColors.textSecondary,
                ),
              ),
              if (trimmedQuery.isNotEmpty) ...[
                const SizedBox(height: 14),
                OutlinedButton(
                  onPressed: () {
                    _searchController.clear();
                    setState(() {});
                    provider.clearSearch();
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    side: const BorderSide(color: AppColors.primaryBorder),
                    minimumSize: const Size(120, 44),
                  ),
                  child: const Text('Clear Search'),
                ),
              ],
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        return _buildPendingQueryRow(
          context: context,
          provider: provider,
          item: items[index],
          isMobile: isMobile,
        );
      },
    );
  }

  Widget _buildPendingQueryRow({
    required BuildContext context,
    required QueriesProvider provider,
    required PendingQueryStudentItem item,
    required bool isMobile,
  }) {
    final coursesLabel = item.formattedCourseNames;
    final planLabel = item.planName.trim().isNotEmpty ? item.planName : 'None';
    final joinedLabel = SubscriptionDateHelper.formatShort(item.joinedAt);

    final editButton = OutlinedButton.icon(
      key: ValueKey('query_edit_btn_${item.id}'),
      onPressed: provider.isSubmitting
          ? null
          : () => _showEditStudentDialog(context, provider, item),
      icon: const Icon(Icons.edit_outlined, size: 16),
      label: const Text('Edit'),
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.primary,
        backgroundColor: AppColors.primaryLight.withValues(alpha: 0.45),
        side: const BorderSide(color: AppColors.primaryBorder),
        minimumSize: const Size(88, 44),
        tapTargetSize: MaterialTapTargetSize.padded,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
      ),
    );

    final avatar = CircleAvatar(
      radius: 20,
      backgroundColor: AppColors.primaryLight,
      child: Text(
        item.initials,
        style: const TextStyle(
          color: AppColors.primary,
          fontWeight: FontWeight.bold,
          fontSize: 13,
        ),
      ),
    );

    return Container(
      key: ValueKey('query_row_${item.id}'),
      padding: EdgeInsets.all(isMobile ? 14 : 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: AppColors.primaryBorder.withValues(alpha: 0.8),
        ),
        boxShadow: AppColors.softShadow,
      ),
      child: isMobile
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    avatar,
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.name,
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            item.email,
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 13,
                            ),
                          ),
                          if (item.phone.trim().isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              item.phone,
                              style: const TextStyle(
                                color: AppColors.textMuted,
                                fontSize: 12.5,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    WcaStatusBadge.approval(item.status, compact: true),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _metaPill(Icons.menu_book_outlined, 'Course: $coursesLabel'),
                    _metaPill(
                      Icons.card_membership_outlined,
                      'Plan: $planLabel',
                    ),
                    _metaPill(
                      Icons.calendar_today_outlined,
                      'Joined: $joinedLabel',
                    ),
                    if (item.collegeName.trim().isNotEmpty)
                      _metaPill(
                        Icons.account_balance_outlined,
                        item.collegeName.trim(),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(width: double.infinity, child: editButton),
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                avatar,
                const SizedBox(width: 14),
                Expanded(
                  flex: 3,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.name,
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        item.phone.trim().isNotEmpty
                            ? '${item.email} · ${item.phone}'
                            : item.email,
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 13,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (item.collegeName.trim().isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          item.collegeName.trim(),
                          style: const TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 12,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        coursesLabel,
                        style: const TextStyle(
                          color: AppColors.primaryDark,
                          fontWeight: FontWeight.w600,
                          fontSize: 13.5,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Plan: $planLabel · Joined $joinedLabel',
                        style: const TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 12,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                WcaStatusBadge.approval(item.status),
                const SizedBox(width: 14),
                editButton,
              ],
            ),
    );
  }

  Widget _metaPill(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.accentLight,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.accentBorder.withValues(alpha: 0.65)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: AppColors.primary),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
