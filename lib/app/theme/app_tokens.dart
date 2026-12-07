import 'package:material_ui/material_ui.dart';

/// Design tokens for 64Trace by KreateKode.
/// Dark-first, deep charcoal surfaces, subtle borders, and a refined green accent.
abstract final class AppColors {
  // Core Dark Surfaces
  static const Color bgPrimary = Color(0xFF0D0F12);
  static const Color bgSurface = Color(0xFF14171C);
  static const Color bgElevated = Color(0xFF1B1F26);
  static const Color bgHover = Color(0xFF222730);

  // Borders & Dividers
  static const Color borderSubtle = Color(0xFF262B34);
  static const Color borderStrong = Color(0xFF343B47);

  // Refined Green Accent
  static const Color accent = Color(0xFF22C55E);
  static const Color accentMuted = Color(0xFF16A34A);
  static const Color accentSubtle = Color(0x1A22C55E);

  // Text Hierarchy (Dark)
  static const Color textPrimary = Color(0xFFF3F4F6);
  static const Color textSecondary = Color(0xFF9CA3AF);
  static const Color textMuted = Color(0xFF6B7280);

  // Semantic Status
  static const Color success = Color(0xFF22C55E);
  static const Color warning = Color(0xFFF59E0B);
  static const Color error = Color(0xFFEF4444);
  static const Color info = Color(0xFF3B82F6);

  // Light Mode Surfaces (Optional preference)
  static const Color lightBgPrimary = Color(0xFFF8FAFC);
  static const Color lightBgSurface = Color(0xFFFFFFFF);
  static const Color lightBgElevated = Color(0xFFF1F5F9);
  static const Color lightBorderSubtle = Color(0xFFE2E8F0);
  static const Color lightTextPrimary = Color(0xFF0F172A);
  static const Color lightTextSecondary = Color(0xFF475569);
}

abstract final class AppSpacing {
  static const double xs = 4.0;
  static const double sm = 8.0;
  static const double md = 12.0;
  static const double lg = 16.0;
  static const double xl = 24.0;
  static const double xxl = 32.0;
}

abstract final class AppRadii {
  static const double sm = 8.0;
  static const double md = 12.0;
  static const double lg = 16.0;
  static const double full = 999.0;
}

abstract final class AppBreakpoints {
  static const double desktop = 720.0;
}
