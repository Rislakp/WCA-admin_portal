import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'provider/unani_rank_provider.dart';
import 'widgets/rank_holder_card.dart';
import 'widgets/rank_holder_table.dart';
import 'widgets/unani_add_edit_rank_dialog.dart';

const Color _primaryColor = Color(0xFF5F0515);
const Color _secondaryText = Color(0xFF4B5563);

class UnaniRankScreen extends StatefulWidget {
  const UnaniRankScreen({super.key});

  @override
  State<UnaniRankScreen> createState() => _UnaniRankScreenState();
}

class _UnaniRankScreenState extends State<UnaniRankScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<UnaniRankProvider>().fetchRanks();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openAddDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const UnaniAddEditRankDialog(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final provider = context.watch<UnaniRankProvider>();
    final double screenWidth = MediaQuery.of(context).size.width;
    final bool isMobile = screenWidth < 768;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: RefreshIndicator(
        onRefresh: () => provider.fetchRanks(),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.all(isMobile ? 16.0 : 24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 2. Summary Metric Cards
              _buildSummaryCards(theme, provider, isMobile),
              const SizedBox(height: 20),

              // 3. Search and Status Filter Controls
              _buildFilterControls(theme, provider, isMobile),
              const SizedBox(height: 20),

              // 4. Main Data Content Area
              _buildMainContent(theme, provider, isMobile),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryCards(
    ThemeData theme,
    UnaniRankProvider provider,
    bool isMobile,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return Wrap(
          spacing: 16,
          runSpacing: 12,
          children: [
            _buildMetricCard(
              theme,
              title: 'Total Rank Holders',
              value: provider.totalCount.toString(),
              icon: Icons.emoji_events_rounded,
              iconColor: _primaryColor,
              width: isMobile ? constraints.maxWidth : 240,
            ),
            _buildMetricCard(
              theme,
              title: 'Active',
              value: provider.activeCount.toString(),
              icon: Icons.check_circle_rounded,
              iconColor: const Color(0xFF10B981),
              width: isMobile ? (constraints.maxWidth - 12) / 2 : 240,
            ),
            _buildMetricCard(
              theme,
              title: 'Inactive',
              value: provider.inactiveCount.toString(),
              icon: Icons.cancel_rounded,
              iconColor: const Color(0xFFEF4444),
              width: isMobile ? (constraints.maxWidth - 12) / 2 : 240,
              trailingAction: _buildAddRankHolderButton(isMobile),
            ),
          ],
        );
      },
    );
  }

  Widget _buildMetricCard(
    ThemeData theme, {
    required String title,
    required String value,
    required IconData icon,
    required Color iconColor,
    required double width,
    Widget? trailingAction,
  }) {
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      width: width,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.dividerColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: trailingAction == null
          ? Row(
              children: [
                _buildMetricIcon(icon, iconColor),
                const SizedBox(width: 14),
                Expanded(child: _buildMetricText(title, value)),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    _buildMetricIcon(icon, iconColor),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        title,
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          color: _secondaryText,
                          fontWeight: FontWeight.w500,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    Text(
                      value,
                      style: GoogleFonts.inter(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    trailingAction,
                  ],
                ),
              ],
            ),
    );
  }

  Widget _buildMetricIcon(IconData icon, Color iconColor) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: iconColor.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(icon, color: iconColor, size: 22),
    );
  }

  Widget _buildMetricText(String title, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          style: GoogleFonts.inter(
            fontSize: 12,
            color: _secondaryText,
            fontWeight: FontWeight.w500,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: GoogleFonts.inter(fontSize: 20, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }

  Widget _buildAddRankHolderButton(bool isMobile) {
    return ElevatedButton.icon(
      onPressed: _openAddDialog,
      style: ElevatedButton.styleFrom(
        backgroundColor: _primaryColor,
        foregroundColor: Colors.white,
        padding: EdgeInsets.symmetric(
          horizontal: isMobile ? 8 : 10,
          vertical: 8,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        elevation: 2,
      ),
      icon: const Icon(Icons.add, size: 16),
      label: Text(
        'Add Rank Holder',
        style: GoogleFonts.inter(
          fontWeight: FontWeight.bold,
          fontSize: isMobile ? 11 : 12,
        ),
      ),
    );
  }

  Widget _buildFilterControls(
    ThemeData theme,
    UnaniRankProvider provider,
    bool isMobile,
  ) {
    return Row(
      children: [
        // Search Input Field
        Expanded(
          child: TextField(
            controller: _searchController,
            onChanged: (val) => provider.setSearchQuery(val),
            decoration: InputDecoration(
              hintText: 'Search rank holders...',
              prefixIcon: const Icon(
                Icons.search_rounded,
                color: _secondaryText,
              ),
              suffixIcon: _searchController.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear, size: 18),
                      onPressed: () {
                        _searchController.clear();
                        provider.setSearchQuery('');
                      },
                    )
                  : null,
              filled: true,
              fillColor: theme.cardColor,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 12,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: theme.dividerColor),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: theme.dividerColor),
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),

        // Status Filter Dropdown
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: theme.dividerColor),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: provider.statusFilter,
              items: const [
                DropdownMenuItem(value: 'All', child: Text('All Status')),
                DropdownMenuItem(value: 'Active', child: Text('Active')),
                DropdownMenuItem(value: 'Inactive', child: Text('Inactive')),
              ],
              onChanged: (val) {
                if (val != null) provider.setStatusFilter(val);
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMainContent(
    ThemeData theme,
    UnaniRankProvider provider,
    bool isMobile,
  ) {
    if (provider.isLoading) {
      return _buildLoadingState();
    }

    if (provider.errorMessage != null && provider.ranks.isEmpty) {
      return _buildErrorState(provider);
    }

    if (provider.ranks.isEmpty) {
      return _buildEmptyState();
    }

    return Container(
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Column(
        children: [
          // Table / Cards View
          isMobile
              ? ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(12),
                  itemCount: provider.ranks.length,
                  itemBuilder: (context, index) {
                    return RankHolderCard(item: provider.ranks[index]);
                  },
                )
              : RankHolderTable(ranks: provider.ranks),

          // Pagination Bar
          if (provider.totalPages > 1) ...[
            const Divider(height: 1),
            _buildPaginationBar(theme, provider),
          ],
        ],
      ),
    );
  }

  Widget _buildLoadingState() {
    return Container(
      height: 300,
      alignment: Alignment.center,
      child: const Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(color: _primaryColor),
          SizedBox(height: 16),
          Text('Loading rank holders...'),
        ],
      ),
    );
  }

  Widget _buildErrorState(UnaniRankProvider provider) {
    return Container(
      padding: const EdgeInsets.all(32),
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline_rounded, color: Colors.red, size: 48),
          const SizedBox(height: 12),
          Text(
            'Failed to load rank holders',
            style: GoogleFonts.inter(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(height: 6),
          Text(
            provider.errorMessage ??
                'An error occurred while communicating with the server.',
            style: GoogleFonts.inter(color: Colors.grey[600], fontSize: 13),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: () => provider.fetchRanks(),
            style: ElevatedButton.styleFrom(
              backgroundColor: _primaryColor,
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.refresh, size: 18),
            label: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      height: 360,
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: _primaryColor.withValues(alpha: 0.08),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.emoji_events_outlined,
                size: 48,
                color: _primaryColor,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'No Unani rank holders found.',
              style: GoogleFonts.inter(
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Create a new rank holder profile to display on the Unani portal.',
              style: GoogleFonts.inter(fontSize: 13, color: _secondaryText),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: _openAddDialog,
              style: ElevatedButton.styleFrom(
                backgroundColor: _primaryColor,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              icon: const Icon(Icons.add, size: 18),
              label: const Text(' Add Rank Holder'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPaginationBar(ThemeData theme, UnaniRankProvider provider) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'Page ${provider.currentPage} of ${provider.totalPages} (${provider.totalCount} total)',
            style: GoogleFonts.inter(fontSize: 13, color: _secondaryText),
          ),
          Row(
            children: [
              IconButton(
                onPressed: provider.currentPage > 1
                    ? () => provider.setPage(provider.currentPage - 1)
                    : null,
                icon: const Icon(Icons.chevron_left_rounded),
                tooltip: 'Previous Page',
              ),
              const SizedBox(width: 8),
              IconButton(
                onPressed: provider.currentPage < provider.totalPages
                    ? () => provider.setPage(provider.currentPage + 1)
                    : null,
                icon: const Icon(Icons.chevron_right_rounded),
                tooltip: 'Next Page',
              ),
            ],
          ),
        ],
      ),
    );
  }
}
