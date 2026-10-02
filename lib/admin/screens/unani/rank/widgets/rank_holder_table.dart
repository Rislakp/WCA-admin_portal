import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../models/unani_rank_holder_model.dart';
import '../provider/unani_rank_provider.dart';
import 'unani_add_edit_rank_dialog.dart';
import 'unani_delete_rank_dialog.dart';

const Color _primaryColor = Color(0xFF5F0515);

class RankHolderTable extends StatelessWidget {
  final List<UnaniRankHolderModel> ranks;

  const RankHolderTable({super.key, required this.ranks});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minWidth: MediaQuery.of(context).size.width - 320,
        ),
        child: DataTable(
          headingRowColor: WidgetStateProperty.all(
            _primaryColor.withValues(alpha: 0.05),
          ),
          horizontalMargin: 20,
          columnSpacing: 24,
          dataRowMaxHeight: 64,
          dataRowMinHeight: 56,
          columns: [
            _buildColumnHeader('PROFILE'),
            _buildColumnHeader('NAME'),
            _buildColumnHeader('EXAM'),
            _buildColumnHeader('RANK'),
            _buildColumnHeader('YEAR'),
            _buildColumnHeader('SCORE'),
            _buildColumnHeader('%'),
            _buildColumnHeader('ORDER'),
            _buildColumnHeader('STATUS'),
            _buildColumnHeader('ACTIONS'),
          ],
          rows: List.generate(ranks.length, (index) {
            final item = ranks[index];
            return DataRow(
              cells: [
                // 1. Profile
                DataCell(_buildProfileAvatar(item.profileImage)),

                // 2. Name
                DataCell(
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        item.name,
                        style: GoogleFonts.inter(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: isDark ? Colors.white : Colors.black87,
                        ),
                      ),
                      if (item.category.isNotEmpty)
                        Text(
                          item.category,
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            color: Colors.grey[500],
                          ),
                        ),
                    ],
                  ),
                ),

                // 3. Exam
                DataCell(
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: _primaryColor.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      item.examName,
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: _primaryColor,
                      ),
                    ),
                  ),
                ),

                // 4. Rank
                DataCell(_buildRankBadge(item.rankLabel)),

                // 5. Year
                DataCell(
                  Text(
                    item.year.toString(),
                    style: GoogleFonts.inter(
                      fontWeight: FontWeight.w500,
                      fontSize: 13,
                    ),
                  ),
                ),

                // 6. Score
                DataCell(
                  Text(
                    item.score != null ? item.score.toString() : '-',
                    style: GoogleFonts.inter(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ),

                // 7. Percentage
                DataCell(
                  Text(
                    item.percentage != null ? '${item.percentage}%' : '-',
                    style: GoogleFonts.inter(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      color: item.percentage != null && item.percentage! >= 90
                          ? const Color(0xFF10B981)
                          : (isDark ? Colors.grey[300] : Colors.grey[800]),
                    ),
                  ),
                ),

                // 8. Order
                DataCell(
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: isDark ? Colors.grey[800] : Colors.grey[200],
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      '#${item.displayOrder}',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),

                // 9. Status Badge
                DataCell(_buildStatusBadge(item.isActive)),

                // 10. Actions
                DataCell(_buildActionsMenu(context, item)),
              ],
            );
          }),
        ),
      ),
    );
  }

  DataColumn _buildColumnHeader(String label) {
    return DataColumn(
      label: Text(
        label,
        style: GoogleFonts.inter(
          fontWeight: FontWeight.bold,
          fontSize: 12,
          color: _primaryColor,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  Widget _buildProfileAvatar(String? profileImage) {
    if (profileImage != null && profileImage.trim().isNotEmpty) {
      return CircleAvatar(
        radius: 18,
        backgroundColor: Colors.grey[200],
        backgroundImage: NetworkImage(profileImage.trim()),
        onBackgroundImageError: (exception, stackTrace) {},
        child: null,
      );
    }

    return CircleAvatar(
      radius: 18,
      backgroundColor: _primaryColor.withValues(alpha: 0.12),
      child: const Icon(Icons.person, size: 20, color: _primaryColor),
    );
  }

  Widget _buildRankBadge(String rankLabel) {
    Color badgeBg = const Color(0xFFFEF3C7);
    Color badgeBorder = const Color(0xFFD97706);
    Color textColor = const Color(0xFFB45309);
    IconData? icon = Icons.workspace_premium_rounded;

    final lower = rankLabel.toLowerCase();
    if (lower.contains('1') ||
        lower.contains('air 01') ||
        lower.contains('air 1')) {
      badgeBg = const Color(0xFFFEF3C7);
      badgeBorder = const Color(0xFFD97706);
      textColor = const Color(0xFFB45309);
    } else if (lower.contains('2') ||
        lower.contains('air 02') ||
        lower.contains('air 2')) {
      badgeBg = const Color(0xFFF3F4F6);
      badgeBorder = const Color(0xFF9CA3AF);
      textColor = const Color(0xFF4B5563);
      icon = Icons.emoji_events_rounded;
    } else if (lower.contains('3') ||
        lower.contains('air 03') ||
        lower.contains('air 3')) {
      badgeBg = const Color(0xFFFFEDD5);
      badgeBorder = const Color(0xFFF97316);
      textColor = const Color(0xFFC2410C);
      icon = Icons.star_rounded;
    } else {
      badgeBg = const Color(0xFFEEF2FF);
      badgeBorder = const Color(0xFF6366F1);
      textColor = const Color(0xFF4338CA);
      icon = null;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: badgeBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: badgeBorder, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: textColor),
            const SizedBox(width: 4),
          ],
          Text(
            rankLabel,
            style: GoogleFonts.inter(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusBadge(bool isActive) {
    if (isActive) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0xFFD1FAE5),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFF10B981)),
        ),
        child: Text(
          'Active',
          style: GoogleFonts.inter(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: const Color(0xFF047857),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFFEE2E2),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFEF4444)),
      ),
      child: Text(
        'Inactive',
        style: GoogleFonts.inter(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          color: const Color(0xFFB91C1C),
        ),
      ),
    );
  }

  Widget _buildActionsMenu(BuildContext context, UnaniRankHolderModel item) {
    return PopupMenuButton<String>(
      icon: const Icon(Icons.more_vert_rounded, size: 20),
      tooltip: 'Actions',
      onSelected: (val) async {
        if (val == 'edit') {
          showDialog(
            context: context,
            barrierDismissible: false,
            builder: (_) => UnaniAddEditRankDialog(rankHolder: item),
          );
        } else if (val == 'toggle_status') {
          try {
            final provider = context.read<UnaniRankProvider>();
            final newStatus = !item.isActive;
            await provider.updateStatus(item.id, newStatus);
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'Rank holder status set to ${newStatus ? "Active" : "Inactive"}.',
                  ),
                  backgroundColor: const Color(0xFF10B981),
                ),
              );
            }
          } catch (e) {
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'Failed to update status: ${e.toString().replaceAll('Exception: ', '')}',
                  ),
                  backgroundColor: const Color(0xFFEF4444),
                ),
              );
            }
          }
        } else if (val == 'delete') {
          showDialog(
            context: context,
            builder: (_) => UnaniDeleteRankDialog(rankHolder: item),
          );
        }
      },
      itemBuilder: (context) => [
        const PopupMenuItem(
          value: 'edit',
          child: Row(
            children: [
              Icon(Icons.edit_outlined, size: 18),
              SizedBox(width: 8),
              Text('Edit'),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'toggle_status',
          child: Row(
            children: [
              Icon(
                item.isActive
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
                size: 18,
                color: item.isActive ? Colors.orange : Colors.green,
              ),
              const SizedBox(width: 8),
              Text(item.isActive ? 'Deactivate' : 'Activate'),
            ],
          ),
        ),
        const PopupMenuItem(
          value: 'delete',
          child: Row(
            children: [
              Icon(
                Icons.delete_outline_rounded,
                size: 18,
                color: Color(0xFFEF4444),
              ),
              SizedBox(width: 8),
              Text('Delete', style: TextStyle(color: Color(0xFFEF4444))),
            ],
          ),
        ),
      ],
    );
  }
}
