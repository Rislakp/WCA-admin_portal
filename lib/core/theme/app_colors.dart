import 'package:flutter/material.dart';

/// Centralized color palette for White Coat Academy.
/// Professional Medical Blue + Navy + White theme.
class AppColors {
  AppColors._();

  // ---------------------------------------------------------------------------
  // Primary Deep Red Palette (#5F0515)
  // ---------------------------------------------------------------------------
  static const Color primary = Color(0xFF5F0515); // Deep Red Primary
  static const Color primaryDark = Color(0xFF45030E); // Darker Deep Red
  static const Color primaryLight = Color(0xFFF9EAEB); // Very light deep red tint
  static const Color primaryHover = Color(0xFF4A0410); // Deep red on hover
  static const Color primaryBorder = Color(0xFFE0B3B9); // Light red border

  // ---------------------------------------------------------------------------
  // Accent & Secondary Gold Palette (#BD851E)
  // ---------------------------------------------------------------------------
  static const Color accent = Color(0xFFBD851E); // Warm Gold Accent
  static const Color accentLight = Color(0xFFFDF8EE); // Very light gold tint
  static const Color accentHover = Color(0xFFA87518); // Gold on hover
  static const Color accentBorder = Color(0xFFE2C992); // Soft gold border
  static const Color secondary = Color(0xFFBD851E); // Gold Secondary
  static const Color secondaryLight = Color(0xFFD49B2C);
  static const Color navy = Color(0xFF5F0515);

  // ---------------------------------------------------------------------------
  // Backgrounds & Surfaces (Clean White)
  // ---------------------------------------------------------------------------
  static const Color background = Color(0xFFFFFFFF); // Clean white background
  static const Color surface = Color(0xFFFFFFFF); // Clean white card surface
  static const Color cardBackground = Color(0xFFFFFFFF);
  static const Color drawerBackground = Color(0xFFFFFFFF);
  static const Color scaffoldBg = Color(0xFFF9FAFB);

  // ---------------------------------------------------------------------------
  // Typography Colors (High Contrast)
  // ---------------------------------------------------------------------------
  static const Color textPrimary = Color(0xFF111827); // Charcoal / Slate 900
  static const Color textSecondary = Color(0xFF4B5563); // Slate 600
  static const Color textMuted = Color(0xFF6B7280); // Slate 500
  static const Color textLight = Color(0xFF9CA3AF);
  static const Color textOnPrimary = Color(0xFFFFFFFF);
  static const Color textOnAccent = Color(0xFFFFFFFF);

  // ---------------------------------------------------------------------------
  // Borders, Lines & Dividers
  // ---------------------------------------------------------------------------
  static const Color border = Color(0xFFE2E8F0); // Soft subtle modern border
  static const Color borderLight = Color(0xFFF1F5F9);
  static const Color divider = Color(0xFFE2E8F0);

  // ---------------------------------------------------------------------------
  // Semantic Status Colors
  // ---------------------------------------------------------------------------
  static const Color success = Color(0xFF10B981);
  static const Color successBg = Color(0xFFDCFCE7);
  static const Color successText = Color(0xFF15803D);

  static const Color warning = Color(0xFFF59E0B);
  static const Color warningBg = Color(0xFFFEF3C7);
  static const Color warningText = Color(0xFFB45309);

  static const Color danger = Color(0xFFEF4444);
  static const Color dangerBg = Color(0xFFFEE2E2);
  static const Color dangerText = Color(0xFFB91C1C);

  static const Color info = Color(0xFF3B82F6);
  static const Color infoBg = Color(0xFFEFF6FF);

  // Status mapping aliases
  static const Color publishedBg = Color(0xFFF9EAEB);
  static const Color publishedText = Color(0xFF5F0515);
  static const Color draftBg = Color(0xFFFEF3C7);
  static const Color draftText = Color(0xFFB45309);
  static const Color archivedBg = Color(0xFFFEE2E2);
  static const Color archivedText = Color(0xFFB91C1C);

  // Admin portal aliases for backwards compatibility
  static const Color adminBlue = primary;
  static const Color adminBlueHover = primaryHover;
  static const Color adminBlueLight = primaryLight;
  static const Color adminBlueBorder = primaryBorder;
  static const Color primaryGreen = primary;

  // ---------------------------------------------------------------------------
  // Radius & Shadows
  // ---------------------------------------------------------------------------
  static const double borderRadius = 12.0;
  static const double cardRadius = 16.0;

  static final List<BoxShadow> softShadow = [
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.04),
      blurRadius: 12,
      offset: const Offset(0, 4),
    ),
  ];

  static final List<BoxShadow> hoverShadow = [
    BoxShadow(
      color: const Color(0xFF5F0515).withValues(alpha: 0.12),
      blurRadius: 20,
      offset: const Offset(0, 8),
    ),
  ];
}
