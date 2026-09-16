import 'package:flutter/material.dart';

class AppColors {
  // ---------------------------------------------------------------------------
  // Primary Palette (Deep Red #5F0515)
  // ---------------------------------------------------------------------------
  static const Color primary = Color(0xFF5F0515); 
  static const Color primaryDark = Color(0xFF45030E);
  static const Color primaryLight = Color(0xFFF9EAEB);
  static const Color primaryHover = Color(0xFF4A0410);
  static const Color primaryBorder = Color(0xFFE0B3B9);
  
  // ---------------------------------------------------------------------------
  // Accent Palette (Gold #BD851E)
  // ---------------------------------------------------------------------------
  static const Color accent = Color(0xFFBD851E);
  static const Color accentLight = Color(0xFFFDF8EE);
  static const Color accentHover = Color(0xFFA87518);
  static const Color accentBorder = Color(0xFFE2C992);
  static const Color secondary = Color(0xFFBD851E);
  static const Color secondaryLight = Color(0xFFD49B2C);

  // Aliases for admin / legacy compatibility
  static const Color adminBlue = primary;
  static const Color adminBlueHover = primaryHover;
  static const Color adminBlueLight = primaryLight;
  static const Color adminBlueBorder = primaryBorder;
  static const Color navy = primary;
  static const Color primaryGreen = primary;
  
  // Neutral Colors (Clean White Background)
  static const Color background = Color(0xFFFFFFFF);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color drawerBackground = Color(0xFFFFFFFF);
  static const Color cardBackground = Color(0xFFFFFFFF);
  static const Color scaffoldBg = Color(0xFFF9FAFB);
  
  // Text Colors (High Contrast on White Background)
  static const Color textPrimary = Color(0xFF111827);
  static const Color textSecondary = Color(0xFF4B5563);
  static const Color textMuted = Color(0xFF6B7280);
  /// Alias for [textMuted] – lighter text used for placeholders and hints.
  static const Color textLight = Color(0xFF9CA3AF);
  static const Color textOnPrimary = Color(0xFFFFFFFF);
  static const Color textOnAccent = Color(0xFFFFFFFF);
  
  // Borders & Dividers (Clean modern soft grey)
  static const Color border = Color(0xFFE2E8F0);
  static const Color borderLight = Color(0xFFF1F5F9);
  static const Color divider = Color(0xFFE2E8F0);
  
  // Status Colors
  static const Color success = Color(0xFF10B981);
  static const Color successBg = Color(0xFFD1FAE5);
  static const Color warning = Color(0xFFF59E0B);
  static const Color warningBg = Color(0xFFFEF3C7);
  static const Color danger = Color(0xFFEF4444);
  static const Color dangerBg = Color(0xFFFEE2E2);
  static const Color info = Color(0xFF3B82F6);
  static const Color infoBg = Color(0xFFDBEAFE);
  
  // Shadows & Radius
  static const double borderRadius = 14.0;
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
      blurRadius: 16,
      offset: const Offset(0, 6),
    ),
  ];
}

typedef AdminColors = AppColors;
