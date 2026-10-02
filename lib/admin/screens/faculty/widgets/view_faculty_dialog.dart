import 'package:flutter/material.dart';
import '../../../../admin/theme/admin_colors.dart';
import '../model/faculty_model.dart';
import 'faculty_avatar.dart';
import 'status_chip.dart';

class ViewFacultyDialog extends StatelessWidget {
  final FacultyModel faculty;

  const ViewFacultyDialog({super.key, required this.faculty});

  static Future<void> show(BuildContext context, FacultyModel faculty) {
    return showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) => ViewFacultyDialog(faculty: faculty),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: Container(
        width: MediaQuery.of(context).size.width < 580
            ? MediaQuery.of(context).size.width * 0.9
            : 520,
        constraints: BoxConstraints(maxHeight: screenHeight * 0.85),
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                FacultyAvatar(faculty: faculty, radius: 22),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        faculty.name,
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF111827),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${faculty.role} • ${faculty.department}',
                        style: const TextStyle(
                          fontSize: 14,
                          color: Color(0xFF6B7280),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                FacultyStatusChip(status: faculty.status),
                const SizedBox(width: 4),
                IconButton(
                  icon: const Icon(
                    Icons.close,
                    color: Color(0xFF9CA3AF),
                    size: 20,
                  ),
                  onPressed: () => Navigator.of(context).pop(),
                  tooltip: 'Close',
                  splashRadius: 20,
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Divider(height: 1, color: Color(0xFFE5E7EB)),
            const SizedBox(height: 12),

            // Scrollable Content Grid
            Flexible(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildInfoTile(
                      'Email Address',
                      faculty.email,
                      Icons.email_outlined,
                    ),
                    const SizedBox(height: 10),
                    _buildInfoTile(
                      'Phone Number',
                      faculty.phone,
                      Icons.phone_outlined,
                    ),
                    const SizedBox(height: 10),
                    _buildInfoTile(
                      'Department / Subject',
                      faculty.department,
                      Icons.school_outlined,
                    ),
                    const SizedBox(height: 10),
                    _buildInfoTile(
                      'Role / Access',
                      faculty.role,
                      Icons.badge_outlined,
                    ),
                    const SizedBox(height: 10),
                    _buildInfoTile(
                      'Qualification',
                      faculty.qualification ?? 'N/A',
                      Icons.workspace_premium_outlined,
                    ),
                    const SizedBox(height: 10),
                    _buildInfoTile(
                      'Assigned Classes / Lectures',
                      '${faculty.totalClasses} Active Classes',
                      Icons.cast_for_education_outlined,
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 12),
            const Divider(height: 1, color: Color(0xFFE5E7EB)),
            const SizedBox(height: 12),

            // Footer
            Align(
              alignment: Alignment.centerRight,
              child: ElevatedButton(
                onPressed: () => Navigator.of(context).pop(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 10,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  elevation: 0,
                ),
                child: const Text(
                  'Close',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoTile(String label, String value, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF9FAFB),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: const Color(0xFF6B7280)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF6B7280),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF111827),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
