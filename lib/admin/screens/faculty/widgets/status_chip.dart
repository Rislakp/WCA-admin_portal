import 'package:flutter/material.dart';

class FacultyStatusChip extends StatelessWidget {
  final String status;
  final VoidCallback? onTap;

  const FacultyStatusChip({
    super.key,
    required this.status,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    Color bgColor;
    Color textColor;
    Color dotColor;
    String displayLabel;

    switch (status.trim().toLowerCase()) {
      case 'active':
        bgColor = const Color(0xFFECFDF5);
        textColor = const Color(0xFF047857);
        dotColor = const Color(0xFF10B981);
        displayLabel = 'Active';
        break;
      case 'on leave':
      case 'onleave':
      case 'leave':
        bgColor = const Color(0xFFFFFBEB);
        textColor = const Color(0xFFB45309);
        dotColor = const Color(0xFFF59E0B);
        displayLabel = 'On Leave';
        break;
      case 'inactive':
      default:
        bgColor = const Color(0xFFF3F4F6);
        textColor = const Color(0xFF4B5563);
        dotColor = const Color(0xFF9CA3AF);
        displayLabel = status.isNotEmpty ? status : 'Inactive';
        break;
    }

    final chipWidget = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(100),
        border: Border.all(
          color: dotColor.withValues(alpha: 0.2),
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: dotColor,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            displayLabel,
            style: TextStyle(
              color: textColor,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );

    if (onTap != null) {
      return InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(100),
        child: chipWidget,
      );
    }

    return chipWidget;
  }
}

