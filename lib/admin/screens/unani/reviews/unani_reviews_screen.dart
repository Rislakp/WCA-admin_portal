import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:homeopathy/admin/models/admin_data_models.dart';
import 'package:homeopathy/admin/widgets/common/admin_pagination.dart';
import 'package:homeopathy/admin/widgets/common/admin_stat_card.dart';
import 'package:homeopathy/admin/widgets/responsive/responsive_layout.dart';
import 'package:homeopathy/models/unani_review_model.dart';

import 'provider/unani_review_provider.dart';
import 'widgets/unani_add_edit_review_dialog.dart';
import 'widgets/unani_delete_review_dialog.dart';

class UnaniReviewsScreen extends StatefulWidget {
  const UnaniReviewsScreen({super.key});

  @override
  State<UnaniReviewsScreen> createState() => _UnaniReviewsScreenState();
}

class _UnaniReviewsScreenState extends State<UnaniReviewsScreen> {
  final ScrollController _horizontalScrollController = ScrollController();
  final ScrollController _verticalScrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<UnaniReviewProvider>().fetchReviews();
    });
  }

  @override
  void dispose() {
    _horizontalScrollController.dispose();
    _verticalScrollController.dispose();
    super.dispose();
  }

  void _showAddDialog(
    BuildContext context,
    UnaniReviewProvider provider,
  ) async {
    final result = await showDialog<UnaniReview>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => const UnaniAddEditReviewDialog(),
    );

    if (result != null && mounted) {
      final success = await provider.createReview(result);
      if (mounted) {
        _showFeedbackSnackBar(
          context,
          success
              ? 'Review added successfully'
              : (provider.errorMessage ?? 'Failed to add review'),
          isError: !success,
        );
      }
    }
  }

  void _showEditDialog(
    BuildContext context,
    UnaniReviewProvider provider,
    UnaniReview review,
  ) async {
    final result = await showDialog<UnaniReview>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => UnaniAddEditReviewDialog(review: review),
    );

    if (result != null && mounted) {
      final success = await provider.updateReview(result);
      if (mounted) {
        _showFeedbackSnackBar(
          context,
          success
              ? 'Review updated successfully'
              : (provider.errorMessage ?? 'Failed to update review'),
          isError: !success,
        );
      }
    }
  }

  void _showDeleteDialog(
    BuildContext context,
    UnaniReviewProvider provider,
    UnaniReview review,
  ) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => UnaniDeleteReviewDialog(review: review),
    );

    if (confirm == true && mounted) {
      final success = await provider.deleteReview(review.id);
      if (mounted) {
        _showFeedbackSnackBar(
          context,
          success
              ? 'Review deleted successfully'
              : (provider.errorMessage ?? 'Failed to delete review'),
          isError: !success,
        );
      }
    }
  }

  void _toggleStatus(
    BuildContext context,
    UnaniReviewProvider provider,
    UnaniReview review,
    bool newStatus,
  ) async {
    final success = await provider.toggleReviewStatus(review.id, newStatus);
    if (mounted) {
      _showFeedbackSnackBar(
        context,
        success
            ? 'Review status updated to ${newStatus ? 'Active' : 'Inactive'}'
            : (provider.errorMessage ?? 'Failed to update status'),
        isError: !success,
      );
    }
  }

  void _showFeedbackSnackBar(
    BuildContext context,
    String message, {
    bool isError = false,
  }) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red[700] : Colors.green[700],
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final provider = context.watch<UnaniReviewProvider>();
    final isMobile = ResponsiveLayout.isMobile(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: RefreshIndicator(
        onRefresh: () => provider.fetchReviews(),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Page Header Subtitle
              Text(
                'Manage student testimonials displayed on the Guide House website.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.brightness == Brightness.dark
                      ? Colors.grey[400]
                      : Colors.grey[600],
                ),
              ),
              const SizedBox(height: 20),

              // 2. Summary Metric Cards
              _buildSummaryCards(provider),
              const SizedBox(height: 24),

              // 3. Search, Filter & Add Controls
              _buildFilterControls(context, theme, provider, isMobile),
              const SizedBox(height: 20),

              // Error banner if any
              if (provider.errorMessage != null && !provider.isLoading) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.red.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: Colors.red.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.error_outline, color: Colors.red),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          provider.errorMessage!,
                          style: const TextStyle(color: Colors.red),
                        ),
                      ),
                      TextButton(
                        onPressed: () => provider.fetchReviews(),
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],

              // 4. Data Content (Table or Responsive Mobile Cards)
              if (provider.isLoading)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(40.0),
                    child: CircularProgressIndicator(),
                  ),
                )
              else if (provider.reviews.isEmpty)
                _buildEmptyState(theme, provider)
              else
                isMobile
                    ? _buildMobileCards(context, theme, provider)
                    : _buildDesktopTable(context, theme, provider),

              const SizedBox(height: 20),

              // 5. Pagination Footer
              if (!provider.isLoading && provider.totalReviews > 0)
                AdminPagination(
                  currentPage: provider.currentPage,
                  totalPages: provider.totalPages,
                  totalRows: provider.totalReviews,
                  rowsPerPage: provider.limit,
                  onPageChanged: (page) => provider.setPage(page),
                  onRowsPerPageChanged: (limit) => provider.setLimit(limit),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryCards(UnaniReviewProvider provider) {
    final statItems = [
      AdminStatItem(
        title: 'TOTAL REVIEWS',
        value: provider.totalReviews.toString(),
        changePercentage: '',
        isPositive: true,
        icon: Icons.rate_review_rounded,
        color: const Color(0xFF5F0515),
      ),
      AdminStatItem(
        title: 'ACTIVE',
        value: provider.activeCount.toString(),
        changePercentage: '',
        isPositive: true,
        icon: Icons.check_circle_rounded,
        color: Colors.green[600]!,
      ),
      AdminStatItem(
        title: 'INACTIVE',
        value: provider.inactiveCount.toString(),
        changePercentage: '',
        isPositive: false,
        icon: Icons.pause_circle_rounded,
        color: Colors.orange[700]!,
      ),
    ];

    return Wrap(
      spacing: 16,
      runSpacing: 16,
      children: statItems
          .map((item) => SizedBox(width: 260, child: AdminStatCard(item: item)))
          .toList(),
    );
  }

  Widget _buildFilterControls(
    BuildContext context,
    ThemeData theme,
    UnaniReviewProvider provider,
    bool isMobile,
  ) {
    final isDark = theme.brightness == Brightness.dark;
    final cardBg = isDark
        ? (theme.cardTheme.color ?? theme.colorScheme.surface)
        : Colors.white;
    final borderColor = isDark
        ? (theme.dividerTheme.color ?? const Color(0xFF2E2E2E))
        : Colors.grey[300]!;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: isMobile
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildSearchTextField(theme, provider, isDark),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _buildStatusDropdown(
                        theme,
                        provider,
                        isDark,
                        borderColor,
                      ),
                    ),
                    const SizedBox(width: 12),
                    ElevatedButton.icon(
                      onPressed: () => _showAddDialog(context, provider),
                      icon: const Icon(Icons.add_rounded, size: 20),
                      label: const Text('Add Review'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF5F0515),
                        foregroundColor: Colors.white,
                        minimumSize: const Size(0, 44),
                      ),
                    ),
                  ],
                ),
              ],
            )
          : Row(
              children: [
                Expanded(child: _buildSearchTextField(theme, provider, isDark)),
                const SizedBox(width: 16),
                _buildStatusDropdown(theme, provider, isDark, borderColor),
                const SizedBox(width: 16),
                ElevatedButton.icon(
                  onPressed: () => _showAddDialog(context, provider),
                  icon: const Icon(Icons.add_rounded, size: 20),
                  label: const Text('Add Review'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF5F0515),
                    foregroundColor: Colors.white,
                    minimumSize: const Size(0, 44),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildSearchTextField(
    ThemeData theme,
    UnaniReviewProvider provider,
    bool isDark,
  ) {
    return SizedBox(
      height: 44,
      child: TextField(
        onChanged: (val) => provider.setSearchQuery(val),
        decoration: InputDecoration(
          hintText: 'Search by student name, subtitle or review...',
          prefixIcon: const Icon(Icons.search_rounded, size: 20),
          suffixIcon: provider.searchQuery.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.clear_rounded, size: 18),
                  onPressed: () => provider.setSearchQuery(''),
                )
              : null,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 0,
          ),
        ),
      ),
    );
  }

  Widget _buildStatusDropdown(
    ThemeData theme,
    UnaniReviewProvider provider,
    bool isDark,
    Color borderColor,
  ) {
    final statusOptions = ['All', 'Active', 'Inactive'];
    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: isDark ? theme.scaffoldBackgroundColor : Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: borderColor),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: provider.statusFilter,
          items: statusOptions.map((opt) {
            return DropdownMenuItem<String>(
              value: opt,
              child: Text(opt, style: const TextStyle(fontSize: 14)),
            );
          }).toList(),
          onChanged: (val) {
            if (val != null) provider.setStatusFilter(val);
          },
        ),
      ),
    );
  }

  Widget _buildDesktopTable(
    BuildContext context,
    ThemeData theme,
    UnaniReviewProvider provider,
  ) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Scrollbar(
        controller: _horizontalScrollController,
        thumbVisibility: true,
        scrollbarOrientation: ScrollbarOrientation.bottom,
        child: SingleChildScrollView(
          controller: _horizontalScrollController,
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 950),
            child: DataTable(
              headingRowColor: WidgetStateProperty.all(
                const Color(0xFF5F0515).withValues(alpha: 0.05),
              ),
              columns: const [
                DataColumn(
                  label: Text(
                    'IMAGE',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                  ),
                ),
                DataColumn(
                  label: Text(
                    'STUDENT NAME',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                  ),
                ),
                DataColumn(
                  label: Text(
                    'SUBTITLE',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                  ),
                ),
                DataColumn(
                  label: Text(
                    'REVIEW',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                  ),
                ),
                DataColumn(
                  label: Text(
                    'RATING',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                  ),
                ),
                DataColumn(
                  label: Text(
                    'ORDER',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                  ),
                ),
                DataColumn(
                  label: Text(
                    'STATUS',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                  ),
                ),
                DataColumn(
                  label: Text(
                    'ACTIONS',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                  ),
                ),
              ],
              rows: provider.reviews.map((review) {
                return DataRow(
                  cells: [
                    // Avatar / Image
                    DataCell(
                      CircleAvatar(
                        radius: 20,
                        backgroundColor: Colors.grey[300],
                        backgroundImage:
                            (review.profileImage != null &&
                                review.profileImage!.isNotEmpty)
                            ? NetworkImage(review.profileImage!)
                            : null,
                        child:
                            (review.profileImage == null ||
                                review.profileImage!.isEmpty)
                            ? const Icon(
                                Icons.person,
                                color: Colors.grey,
                                size: 20,
                              )
                            : null,
                      ),
                    ),
                    // Name
                    DataCell(
                      Text(
                        review.name,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    // Subtitle
                    DataCell(
                      Text(
                        review.subtitle.isNotEmpty ? review.subtitle : '—',
                        style: TextStyle(color: Colors.grey[700], fontSize: 13),
                      ),
                    ),
                    // Review text (truncated with tooltip)
                    DataCell(
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 260),
                        child: Tooltip(
                          message: review.review,
                          child: Text(
                            review.review,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13),
                          ),
                        ),
                      ),
                    ),
                    // Rating Stars
                    DataCell(_buildStarRating(review.rating)),
                    // Display Order
                    DataCell(
                      Text(
                        review.displayOrder.toString(),
                        style: const TextStyle(fontWeight: FontWeight.w500),
                      ),
                    ),
                    // Status Toggle Switch
                    DataCell(
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Switch(
                            value: review.isActive,
                            onChanged: provider.isTogglingStatus
                                ? null
                                : (val) => _toggleStatus(
                                    context,
                                    provider,
                                    review,
                                    val,
                                  ),
                          ),
                          Text(
                            review.isActive ? 'Active' : 'Inactive',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: review.isActive
                                  ? Colors.green[700]
                                  : Colors.red[700],
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Actions (Edit, Delete)
                    DataCell(
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(
                              Icons.edit_outlined,
                              color: Colors.blue,
                              size: 20,
                            ),
                            tooltip: 'Edit Review',
                            onPressed: () =>
                                _showEditDialog(context, provider, review),
                          ),
                          IconButton(
                            icon: const Icon(
                              Icons.delete_outline,
                              color: Colors.red,
                              size: 20,
                            ),
                            tooltip: 'Delete Review',
                            onPressed: () =>
                                _showDeleteDialog(context, provider, review),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              }).toList(),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMobileCards(
    BuildContext context,
    ThemeData theme,
    UnaniReviewProvider provider,
  ) {
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: provider.reviews.length,
      separatorBuilder: (_, __) => const SizedBox(height: 16),
      itemBuilder: (context, index) {
        final review = provider.reviews[index];
        return Card(
          elevation: 2,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 24,
                      backgroundColor: Colors.grey[300],
                      backgroundImage:
                          (review.profileImage != null &&
                              review.profileImage!.isNotEmpty)
                          ? NetworkImage(review.profileImage!)
                          : null,
                      child:
                          (review.profileImage == null ||
                              review.profileImage!.isEmpty)
                          ? const Icon(
                              Icons.person,
                              color: Colors.grey,
                              size: 24,
                            )
                          : null,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            review.name,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                          if (review.subtitle.isNotEmpty)
                            Text(
                              review.subtitle,
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.grey[600],
                              ),
                            ),
                        ],
                      ),
                    ),
                    _buildStarRating(review.rating),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  '"${review.review}"',
                  style: const TextStyle(
                    fontStyle: FontStyle.italic,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 12),
                const Divider(),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const Text('Status: ', style: TextStyle(fontSize: 13)),
                        Switch(
                          value: review.isActive,
                          onChanged: provider.isTogglingStatus
                              ? null
                              : (val) => _toggleStatus(
                                  context,
                                  provider,
                                  review,
                                  val,
                                ),
                        ),
                        Text(
                          review.isActive ? 'Active' : 'Inactive',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: review.isActive
                                ? Colors.green[700]
                                : Colors.red[700],
                          ),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        Text(
                          'Order: ${review.displayOrder}',
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.grey[700],
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          icon: const Icon(
                            Icons.edit_outlined,
                            color: Colors.blue,
                            size: 20,
                          ),
                          onPressed: () =>
                              _showEditDialog(context, provider, review),
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.delete_outline,
                            color: Colors.red,
                            size: 20,
                          ),
                          onPressed: () =>
                              _showDeleteDialog(context, provider, review),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildStarRating(double rating) {
    final fullStars = rating.floor();
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(5, (index) {
        return Icon(
          index < fullStars ? Icons.star_rounded : Icons.star_outline_rounded,
          color: const Color(0xFFFFB800),
          size: 18,
        );
      }),
    );
  }

  Widget _buildEmptyState(ThemeData theme, UnaniReviewProvider provider) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 48.0),
        child: Column(
          children: [
            Icon(Icons.rate_review_outlined, size: 64, color: Colors.grey[400]),
            const SizedBox(height: 16),
            const Text(
              'No Student Reviews Found',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(
              provider.searchQuery.isNotEmpty || provider.statusFilter != 'All'
                  ? 'No reviews match your search/filter parameters.'
                  : 'Start by adding a student testimonial to display on the landing page.',
              style: TextStyle(color: Colors.grey[600]),
            ),
          ],
        ),
      ),
    );
  }
}
