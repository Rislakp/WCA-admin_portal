import 'package:flutter/material.dart';
import '../model/faculty_model.dart';
import 'faculty_row.dart';

/// Reusable circular avatar widget for faculty members.
///
/// Displays [faculty.profileImage] (HTTP URL) when a valid URL is present.
/// Falls back to coloured initials when:
///   - profileImage is null / empty
///   - the network image fails to load (404, CORS, any error)
///
/// Using [Image.network] with [errorBuilder] avoids the [CircleAvatar]
/// limitation where [backgroundImage] always hides the [child] widget,
/// even on load failure.
class FacultyAvatar extends StatelessWidget {
  final FacultyModel faculty;
  final double radius;

  const FacultyAvatar({
    super.key,
    required this.faculty,
    this.radius = 18,
  });

  @override
  Widget build(BuildContext context) {
    final avatarColor = FacultyRow.getAvatarBgColor(faculty.name);
    final imgUrl = faculty.profileImage?.trim();
    final hasValidUrl = imgUrl != null && imgUrl.isNotEmpty && imgUrl.startsWith('http');

    final initialsWidget = CircleAvatar(
      radius: radius,
      backgroundColor: avatarColor.withValues(alpha: 0.12),
      child: Text(
        faculty.avatarText,
        style: TextStyle(
          color: avatarColor,
          fontWeight: FontWeight.bold,
          fontSize: radius * 0.83,
        ),
      ),
    );

    if (!hasValidUrl) {
      return initialsWidget;
    }

    return ClipOval(
      child: SizedBox.square(
        dimension: radius * 2,
        child: Image.network(
          imgUrl,
          fit: BoxFit.cover,
          // Fallback to initials on any network/decode error
          errorBuilder: (context, error, stackTrace) => initialsWidget,
          // Show initials while loading (avoids blank flash)
          loadingBuilder: (context, child, loadingProgress) {
            if (loadingProgress == null) return child;
            return initialsWidget;
          },
        ),
      ),
    );
  }
}
