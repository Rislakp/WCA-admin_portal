import 'dart:convert';
import 'package:flutter/material.dart';
import '../model/faculty_model.dart';
import 'status_chip.dart';
import '../../students/widgets/action_buttons.dart';

class FacultyRow {
  static Color getAvatarBgColor(String name) {
    final hash = name.hashCode;
    final colors = [
      const Color(0xFF3B82F6), // Blue
      const Color(0xFF10B981), // Emerald
      const Color(0xFF8B5CF6), // Purple
      const Color(0xFFF59E0B), // Amber
      const Color(0xFFEC4899), // Pink
      const Color(0xFF06B6D4), // Cyan
    ];
    return colors[hash.abs() % colors.length];
  }

  static DataRow buildDataRow(
    BuildContext context,
    FacultyModel faculty, {
    required VoidCallback onView,
    required VoidCallback onEdit,
    required VoidCallback onDelete,
    VoidCallback? onStatusTap,
  }) {
    final avatarColor = getAvatarBgColor(faculty.name);
    return DataRow(
      cells: [
        // PROFILE (Avatar/Initials badge)
        DataCell(
          Builder(
            builder: (_) {
              ImageProvider? imgProvider;
              if (faculty.profileImage != null && faculty.profileImage!.trim().isNotEmpty) {
                final imgStr = faculty.profileImage!.trim();
                if (imgStr.startsWith('data:image')) {
                  try {
                    imgProvider = MemoryImage(base64Decode(imgStr.split(',').last));
                  } catch (_) {}
                } else if (imgStr.startsWith('http')) {
                  imgProvider = NetworkImage(imgStr);
                }
              }

              return CircleAvatar(
                radius: 18,
                backgroundColor: avatarColor.withValues(alpha: 0.12),
                backgroundImage: imgProvider,
                child: imgProvider == null
                    ? Text(
                        faculty.avatarText,
                        style: TextStyle(
                          color: avatarColor,
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      )
                    : null,
              );
            },
          ),
        ),
        // NAME (Faculty full name)
        DataCell(
          Text(
            faculty.name,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              color: Color(0xFF111827),
              fontSize: 16,
            ),
          ),
        ),
        // EMAIL (Email address)
        DataCell(
          Text(
            faculty.email,
            style: const TextStyle(
              color: Color(0xFF4B5563),
              fontSize: 16,
            ),
          ),
        ),
        // PHONE (Phone number)
        DataCell(
          Text(
            faculty.phone,
            style: const TextStyle(
              color: Color(0xFF4B5563),
              fontSize: 16,
            ),
          ),
        ),
        // DEPARTMENT / SUBJECT
        DataCell(
          Text(
            faculty.department,
            style: const TextStyle(
              color: Color(0xFF111827),
              fontWeight: FontWeight.w500,
              fontSize: 16,
            ),
          ),
        ),
        // ROLE / ACCESS
        DataCell(
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xFFF3F4F6),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              faculty.role,
              style: const TextStyle(
                color: Color(0xFF374151),
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ),
        // STATUS (Badge: Active, On Leave, Inactive)
        DataCell(
          FacultyStatusChip(
            status: faculty.status,
            onTap: onStatusTap ?? onView,
          ),
        ),
        // ACTIONS (View, Edit, Delete icon buttons)
        DataCell(
          ActionButtons(
            onViewPressed: onView,
            onEditPressed: onEdit,
            onDeletePressed: onDelete,
          ),
        ),
      ],
    );
  }
}

