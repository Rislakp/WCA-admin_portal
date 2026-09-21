import 'package:flutter/material.dart';
import 'dart:convert';
import '../model/faculty_model.dart';
import 'status_chip.dart';
import 'faculty_row.dart';
import '../../students/widgets/action_buttons.dart';

class FacultyMobileCard extends StatelessWidget {
  final FacultyModel faculty;
  final VoidCallback onView;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback? onStatusTap;

  const FacultyMobileCard({
    super.key,
    required this.faculty,
    required this.onView,
    required this.onEdit,
    required this.onDelete,
    this.onStatusTap,
  });

  @override
  Widget build(BuildContext context) {
    final avatarColor = FacultyRow.getAvatarBgColor(faculty.name);
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: Color(0xFFE5E7EB)),
      ),
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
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
                      radius: 20,
                      backgroundColor: avatarColor.withValues(alpha: 0.12),
                      backgroundImage: imgProvider,
                      child: imgProvider == null
                          ? Text(
                              faculty.avatarText,
                              style: TextStyle(
                                color: avatarColor,
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            )
                          : null,
                    );
                  },
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        faculty.name,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF111827),
                          fontSize: 17,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        faculty.email,
                        style: const TextStyle(
                          color: Color(0xFF6B7280),
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
                FacultyStatusChip(
                  status: faculty.status,
                  onTap: onStatusTap ?? onView,
                ),
              ],
            ),
            const Divider(height: 24, color: Color(0xFFF3F4F6)),
            _buildInfoRow('Phone', faculty.phone),
            const SizedBox(height: 8),
            _buildInfoRow('Department / Subject', faculty.department, isHighlight: true),
            const SizedBox(height: 8),
            _buildInfoRow('Role / Access', faculty.role, isBadge: true),
            const Divider(height: 24, color: Color(0xFFF3F4F6)),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Actions',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF9CA3AF),
                  ),
                ),
                ActionButtons(
                  onViewPressed: onView,
                  onEditPressed: onEdit,
                  onDeletePressed: onDelete,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value, {bool isHighlight = false, bool isBadge = false}) {
    Widget valueWidget;
    if (isBadge) {
      valueWidget = Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0xFFF3F3F6),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          value,
          style: const TextStyle(
            color: Color(0xFF374151),
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
      );
    } else {
      valueWidget = Text(
        value,
        style: TextStyle(
          color: isHighlight ? const Color(0xFF111827) : const Color(0xFF4B5563),
          fontWeight: isHighlight ? FontWeight.w600 : FontWeight.normal,
          fontSize: 15,
        ),
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 15,
            color: Color(0xFF6B7280),
          ),
        ),
        valueWidget,
      ],
    );
  }
}

