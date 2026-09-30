import 'package:flutter/material.dart';

class ActionButtons extends StatelessWidget {
  final VoidCallback? onViewPressed;
  final VoidCallback onEditPressed;
  final VoidCallback onDeletePressed;
  final VoidCallback? onApprovePressed;
  final VoidCallback? onRejectPressed;
  final bool isApproving;
  final bool isDeleting;

  const ActionButtons({
    super.key,
    this.onViewPressed,
    required this.onEditPressed,
    required this.onDeletePressed,
    this.onApprovePressed,
    this.onRejectPressed,
    this.isApproving = false,
    this.isDeleting = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (isApproving) ...[
          Container(
            padding: const EdgeInsets.all(7.0),
            child: const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2.2,
                valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF10B981)),
              ),
            ),
          ),
          const SizedBox(width: 6),
        ] else if (onApprovePressed != null) ...[
          _buildActionButton(
            context: context,
            icon: Icons.check_circle_outline_rounded,
            color: const Color(0xFF10B981), // Emerald Green
            tooltip: 'Approve Student',
            onPressed: onApprovePressed!,
          ),
          const SizedBox(width: 6),
        ],
        if (onRejectPressed != null) ...[
          _buildActionButton(
            context: context,
            icon: Icons.cancel_outlined,
            color: const Color(0xFFF97316), // Orange / Red
            tooltip: 'Reject Student',
            onPressed: onRejectPressed!,
          ),
          const SizedBox(width: 6),
        ],
        if (onViewPressed != null) ...[
          _buildActionButton(
            context: context,
            icon: Icons.visibility_outlined,
            color: const Color(0xFF3B82F6), // Blue
            tooltip: 'View Details',
            onPressed: onViewPressed!,
          ),
          const SizedBox(width: 6),
        ],
        _buildActionButton(
          context: context,
          icon: Icons.edit_outlined,
          color: const Color(0xFF10B981), // Emerald
          tooltip: 'Edit Student',
          onPressed: onEditPressed,
        ),
        const SizedBox(width: 6),
        if (isDeleting) ...[
          Container(
            padding: const EdgeInsets.all(7.0),
            child: const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2.2,
                valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFEF4444)),
              ),
            ),
          ),
        ] else ...[
          _buildActionButton(
            context: context,
            icon: Icons.delete_outline_rounded,
            color: const Color(0xFFEF4444), // Red
            tooltip: 'Delete Student',
            onPressed: onDeletePressed,
          ),
        ],
      ],
    );
  }

  Widget _buildActionButton({
    required BuildContext context,
    required IconData icon,
    required Color color,
    required String tooltip,
    required VoidCallback onPressed,
  }) {
    return Tooltip(
      message: tooltip,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onPressed,
            customBorder: const CircleBorder(),
            hoverColor: color.withValues(alpha: 0.08),
            splashColor: color.withValues(alpha: 0.12),
            child: Padding(
              padding: const EdgeInsets.all(7.0),
              child: Icon(
                icon,
                size: 18,
                color: color,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
