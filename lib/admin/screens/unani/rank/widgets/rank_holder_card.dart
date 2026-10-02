import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../models/unani_rank_holder_model.dart';
import '../provider/unani_rank_provider.dart';
import 'unani_add_edit_rank_dialog.dart';
import 'unani_delete_rank_dialog.dart';

const Color _primaryColor = Color(0xFF5F0515);

class RankHolderCard extends StatelessWidget {
  final UnaniRankHolderModel item;

  const RankHolderCard({super.key, required this.item});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // Avatar
              if (item.profileImage != null &&
                  item.profileImage!.trim().isNotEmpty)
                CircleAvatar(
                  radius: 20,
                  backgroundColor: Colors.grey[200],
                  backgroundImage: NetworkImage(item.profileImage!.trim()),
                )
              else
                CircleAvatar(
                  radius: 20,
                  backgroundColor: _primaryColor.withValues(alpha: 0.12),
                  child: const Icon(
                    Icons.person,
                    size: 22,
                    color: _primaryColor,
                  ),
                ),
              const SizedBox(width: 12),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      style: GoogleFonts.inter(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      '${item.examName} (${item.year}) • ${item.category}',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: Colors.grey[600],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),

              // Status badge
              _buildStatusBadge(item.isActive),

              // Actions menu
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert_rounded, size: 20),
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
                      await provider.updateStatus(item.id, !item.isActive);
                    } catch (_) {}
                  } else if (val == 'delete') {
                    showDialog(
                      context: context,
                      builder: (_) => UnaniDeleteRankDialog(rankHolder: item),
                    );
                  }
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(value: 'edit', child: Text('Edit')),
                  PopupMenuItem(
                    value: 'toggle_status',
                    child: Text(item.isActive ? 'Deactivate' : 'Activate'),
                  ),
                  const PopupMenuItem(
                    value: 'delete',
                    child: Text('Delete', style: TextStyle(color: Colors.red)),
                  ),
                ],
              ),
            ],
          ),

          const Divider(height: 20),

          // Details row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildInfoTile(
                'Rank',
                item.rankLabel,
                isBold: true,
                textColor: _primaryColor,
              ),
              _buildInfoTile(
                'Score',
                item.score != null ? item.score.toString() : '-',
              ),
              _buildInfoTile(
                'Percentage',
                item.percentage != null ? '${item.percentage}%' : '-',
              ),
              _buildInfoTile('Order', '#${item.displayOrder}'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildInfoTile(
    String label,
    String value, {
    bool isBold = false,
    Color? textColor,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.inter(fontSize: 11, color: Colors.grey[500]),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: GoogleFonts.inter(
            fontSize: 13,
            fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
            color: textColor,
          ),
        ),
      ],
    );
  }

  Widget _buildStatusBadge(bool isActive) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: isActive ? const Color(0xFFD1FAE5) : const Color(0xFFFEE2E2),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        isActive ? 'Active' : 'Inactive',
        style: GoogleFonts.inter(
          fontSize: 11,
          fontWeight: FontWeight.bold,
          color: isActive ? const Color(0xFF047857) : const Color(0xFFB91C1C),
        ),
      ),
    );
  }
}
