import 'package:flutter/material.dart';

/// Displays a course catalog banner image inside a uniform 4:3 frame with
/// `BoxFit.contain` and `Alignment.center` over a subtle soft-tinted backdrop
/// so the full image stays visible without cropping or distortion while keeping
/// every catalog grid card identical in size.
class CourseAdaptiveBanner extends StatelessWidget {
  final String imageUrl;
  final Widget fallback;
  final double aspectRatio;
  final Gradient? backgroundGradient;
  final Color? bottomBorderColor;
  final Color loadingIndicatorColor;

  const CourseAdaptiveBanner({
    super.key,
    required this.imageUrl,
    required this.fallback,
    this.aspectRatio = 4 / 3,
    this.backgroundGradient,
    this.bottomBorderColor,
    this.loadingIndicatorColor = const Color(0xFF5F0515),
  });

  @override
  Widget build(BuildContext context) {
    final trimmedUrl = imageUrl.trim();
    if (trimmedUrl.isEmpty) {
      return AspectRatio(
        aspectRatio: aspectRatio,
        child: fallback,
      );
    }

    final Gradient effectiveGradient =
        backgroundGradient ??
        const LinearGradient(
          colors: [Color(0xFFF8FAFC), Color(0xFFF1F5F9)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        );

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: effectiveGradient,
        border: bottomBorderColor != null
            ? Border(bottom: BorderSide(color: bottomBorderColor!))
            : null,
      ),
      child: AspectRatio(
        aspectRatio: aspectRatio,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Image.network(
            trimmedUrl,
            fit: BoxFit.contain,
            alignment: Alignment.center,
            width: double.infinity,
            height: double.infinity,
            loadingBuilder: (context, child, loadingProgress) {
              if (loadingProgress == null) return child;
              return Center(
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      loadingIndicatorColor,
                    ),
                  ),
                ),
              );
            },
            errorBuilder: (context, error, stackTrace) => ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: fallback,
            ),
          ),
        ),
      ),
    );
  }
}
