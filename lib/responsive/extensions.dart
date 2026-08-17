import 'package:flutter/material.dart';

/// Responsive extension methods on [BuildContext].
extension ResponsiveExtensions on BuildContext {
  double get screenWidth => MediaQuery.of(this).size.width;
  double get screenHeight => MediaQuery.of(this).size.height;

  bool get isMobile => screenWidth < 768;
  bool get isTablet => screenWidth >= 768 && screenWidth < 1100;
  bool get isDesktop => screenWidth >= 1100;

  /// Returns [mobileValue] on mobile, [tabletValue] on tablet, or [desktopValue]
  /// on desktop. Falls back to the next smaller value if a specific one is null.
  T responsiveValue<T>({
    required T mobile,
    T? tablet,
    required T desktop,
  }) {
    if (isDesktop) return desktop;
    if (isTablet) return tablet ?? desktop;
    return mobile;
  }
}
