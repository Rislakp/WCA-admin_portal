import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../models/unani_rank_holder_model.dart';
import '../provider/unani_rank_provider.dart';

class UnaniDeleteRankDialog extends StatefulWidget {
  final UnaniRankHolderModel rankHolder;

  const UnaniDeleteRankDialog({super.key, required this.rankHolder});

  @override
  State<UnaniDeleteRankDialog> createState() => _UnaniDeleteRankDialogState();
}

class _UnaniDeleteRankDialogState extends State<UnaniDeleteRankDialog> {
  bool _isDeleting = false;

  Future<void> _confirmDelete() async {
    setState(() => _isDeleting = true);

    final provider = context.read<UnaniRankProvider>();

    try {
      final success = await provider.deleteRank(widget.rankHolder.id);
      if (mounted) {
        Navigator.of(context).pop(true);
        if (success) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Rank holder "${widget.rankHolder.name}" deleted successfully.',
              ),
              backgroundColor: const Color(0xFF10B981),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isDeleting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Failed to delete rank holder: ${e.toString().replaceAll('Exception: ', '')}',
            ),
            backgroundColor: const Color(0xFFEF4444),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFFEF4444).withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.warning_amber_rounded,
              color: Color(0xFFEF4444),
              size: 24,
            ),
          ),
          const SizedBox(width: 12),
          Text(
            'Delete Rank Holder?',
            style: GoogleFonts.inter(fontWeight: FontWeight.bold, fontSize: 18),
          ),
        ],
      ),
      content: Text(
        'Are you sure you want to delete this rank holder "${widget.rankHolder.name}"? This action cannot be undone.',
        style: GoogleFonts.inter(
          fontSize: 14,
          color: theme.textTheme.bodyMedium?.color,
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isDeleting
              ? null
              : () => Navigator.of(context).pop(false),
          child: Text(
            'Cancel',
            style: GoogleFonts.inter(color: Colors.grey[700]),
          ),
        ),
        ElevatedButton(
          onPressed: _isDeleting ? null : _confirmDelete,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFFEF4444),
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          child: _isDeleting
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : Text(
                  'Delete',
                  style: GoogleFonts.inter(fontWeight: FontWeight.bold),
                ),
        ),
      ],
    );
  }
}
