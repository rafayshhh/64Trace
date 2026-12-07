import 'package:material_ui/material_ui.dart';

/// Supported application-wide visual themes for 64Trace.
enum AppThemePreset {
  traceDefault,
  midnight,
  graphite,
  forest,
  ocean,
  warmSand,
  classic;

  String get displayName => switch (this) {
    AppThemePreset.traceDefault => '64Trace Default',
    AppThemePreset.midnight => 'Midnight',
    AppThemePreset.graphite => 'Graphite',
    AppThemePreset.forest => 'Forest',
    AppThemePreset.ocean => 'Ocean',
    AppThemePreset.warmSand => 'Warm Sand',
    AppThemePreset.classic => 'Classic',
  };

  String get description => switch (this) {
    AppThemePreset.traceDefault => 'Logo-inspired slate & emerald',
    AppThemePreset.midnight => 'Deep indigo & crisp cyan',
    AppThemePreset.graphite => 'Neutral charcoal & amber',
    AppThemePreset.forest => 'Muted pine & sage green',
    AppThemePreset.ocean => 'Cool slate-blue & cerulean',
    AppThemePreset.warmSand => 'Warm parchment & terracotta',
    AppThemePreset.classic => 'Traditional tournament walnut',
  };
}

/// Interface density preference.
enum InterfaceDensity {
  comfortable,
  compact;

  String get displayName => switch (this) {
    InterfaceDensity.comfortable => 'Comfortable',
    InterfaceDensity.compact => 'Compact',
  };

  VisualDensity get visualDensity => switch (this) {
    InterfaceDensity.comfortable => VisualDensity.standard,
    InterfaceDensity.compact => VisualDensity.compact,
  };
}

/// Semantic color tokens for 64Trace, exposed via [ThemeExtension].
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.bgPrimary,
    required this.bgSurface,
    required this.bgElevated,
    required this.bgHover,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.borderSubtle,
    required this.borderStrong,
    required this.accent,
    required this.accentMuted,
    required this.accentSubtle,
    required this.onAccent,
    required this.success,
    required this.warning,
    required this.error,
    required this.info,
    required this.selectedSurface,
    required this.disabledSurface,
    required this.disabledText,
    required this.chartPrimary,
    required this.chartSecondary,
    required this.chartGrid,
  });

  final Color bgPrimary;
  final Color bgSurface;
  final Color bgElevated;
  final Color bgHover;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color borderSubtle;
  final Color borderStrong;
  final Color accent;
  final Color accentMuted;
  final Color accentSubtle;
  final Color onAccent;
  final Color success;
  final Color warning;
  final Color error;
  final Color info;
  final Color selectedSurface;
  final Color disabledSurface;
  final Color disabledText;
  final Color chartPrimary;
  final Color chartSecondary;
  final Color chartGrid;

  static AppPalette resolve(AppThemePreset preset, Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    return switch (preset) {
      AppThemePreset.traceDefault =>
        isDark
            ? const AppPalette(
                bgPrimary: Color(0xFF0D0F12),
                bgSurface: Color(0xFF14171C),
                bgElevated: Color(0xFF1B1F26),
                bgHover: Color(0xFF222730),
                textPrimary: Color(0xFFF3F4F6),
                textSecondary: Color(0xFF9CA3AF),
                textMuted: Color(0xFF6B7280),
                borderSubtle: Color(0xFF262B34),
                borderStrong: Color(0xFF343B47),
                accent: Color(0xFF22C55E),
                accentMuted: Color(0xFF16A34A),
                accentSubtle: Color(0x1A22C55E),
                onAccent: Color(0xFF052E16),
                success: Color(0xFF22C55E),
                warning: Color(0xFFF59E0B),
                error: Color(0xFFEF4444),
                info: Color(0xFF3B82F6),
                selectedSurface: Color(0x2622C55E),
                disabledSurface: Color(0xFF181B20),
                disabledText: Color(0xFF4B5563),
                chartPrimary: Color(0xFF22C55E),
                chartSecondary: Color(0xFF38BDF8),
                chartGrid: Color(0xFF262B34),
              )
            : const AppPalette(
                bgPrimary: Color(0xFFF8FAFC),
                bgSurface: Color(0xFFFFFFFF),
                bgElevated: Color(0xFFF1F5F9),
                bgHover: Color(0xFFE2E8F0),
                textPrimary: Color(0xFF0F172A),
                textSecondary: Color(0xFF475569),
                textMuted: Color(0xFF64748B),
                borderSubtle: Color(0xFFE2E8F0),
                borderStrong: Color(0xFFCBD5E1),
                accent: Color(0xFF16A34A),
                accentMuted: Color(0xFF15803D),
                accentSubtle: Color(0x1A16A34A),
                onAccent: Color(0xFFFFFFFF),
                success: Color(0xFF16A34A),
                warning: Color(0xFFD97706),
                error: Color(0xFFDC2626),
                info: Color(0xFF2563EB),
                selectedSurface: Color(0x1F16A34A),
                disabledSurface: Color(0xFFF1F5F9),
                disabledText: Color(0xFF94A3B8),
                chartPrimary: Color(0xFF16A34A),
                chartSecondary: Color(0xFF0284C7),
                chartGrid: Color(0xFFE2E8F0),
              ),
      AppThemePreset.midnight =>
        isDark
            ? const AppPalette(
                bgPrimary: Color(0xFF090D16),
                bgSurface: Color(0xFF101726),
                bgElevated: Color(0xFF182238),
                bgHover: Color(0xFF212E4A),
                textPrimary: Color(0xFFF1F5F9),
                textSecondary: Color(0xFF94A3B8),
                textMuted: Color(0xFF64748B),
                borderSubtle: Color(0xFF1E293B),
                borderStrong: Color(0xFF334155),
                accent: Color(0xFF38BDF8),
                accentMuted: Color(0xFF0284C7),
                accentSubtle: Color(0x1A38BDF8),
                onAccent: Color(0xFF082F49),
                success: Color(0xFF22C55E),
                warning: Color(0xFFF59E0B),
                error: Color(0xFFF87171),
                info: Color(0xFF60A5FA),
                selectedSurface: Color(0x2638BDF8),
                disabledSurface: Color(0xFF131C2E),
                disabledText: Color(0xFF475569),
                chartPrimary: Color(0xFF38BDF8),
                chartSecondary: Color(0xFF818CF8),
                chartGrid: Color(0xFF1E293B),
              )
            : const AppPalette(
                bgPrimary: Color(0xFFF0F4F8),
                bgSurface: Color(0xFFFFFFFF),
                bgElevated: Color(0xFFE2E8F0),
                bgHover: Color(0xFFCBD5E1),
                textPrimary: Color(0xFF0F172A),
                textSecondary: Color(0xFF334155),
                textMuted: Color(0xFF64748B),
                borderSubtle: Color(0xFFCBD5E1),
                borderStrong: Color(0xFF94A3B8),
                accent: Color(0xFF0284C7),
                accentMuted: Color(0xFF0369A1),
                accentSubtle: Color(0x1A0284C7),
                onAccent: Color(0xFFFFFFFF),
                success: Color(0xFF16A34A),
                warning: Color(0xFFD97706),
                error: Color(0xFFDC2626),
                info: Color(0xFF2563EB),
                selectedSurface: Color(0x1F0284C7),
                disabledSurface: Color(0xFFE2E8F0),
                disabledText: Color(0xFF94A3B8),
                chartPrimary: Color(0xFF0284C7),
                chartSecondary: Color(0xFF4F46E5),
                chartGrid: Color(0xFFCBD5E1),
              ),
      AppThemePreset.graphite =>
        isDark
            ? const AppPalette(
                bgPrimary: Color(0xFF121212),
                bgSurface: Color(0xFF1C1C1E),
                bgElevated: Color(0xFF262629),
                bgHover: Color(0xFF303034),
                textPrimary: Color(0xFFF4F4F5),
                textSecondary: Color(0xFFA1A1AA),
                textMuted: Color(0xFF71717A),
                borderSubtle: Color(0xFF27272A),
                borderStrong: Color(0xFF3F3F46),
                accent: Color(0xFFF59E0B),
                accentMuted: Color(0xFFD97706),
                accentSubtle: Color(0x1AF59E0B),
                onAccent: Color(0xFF451A03),
                success: Color(0xFF22C55E),
                warning: Color(0xFFF59E0B),
                error: Color(0xFFEF4444),
                info: Color(0xFF38BDF8),
                selectedSurface: Color(0x26F59E0B),
                disabledSurface: Color(0xFF1F1F22),
                disabledText: Color(0xFF52525B),
                chartPrimary: Color(0xFFF59E0B),
                chartSecondary: Color(0xFFA1A1AA),
                chartGrid: Color(0xFF27272A),
              )
            : const AppPalette(
                bgPrimary: Color(0xFFFAFAFA),
                bgSurface: Color(0xFFFFFFFF),
                bgElevated: Color(0xFFF4F4F5),
                bgHover: Color(0xFFE4E4E7),
                textPrimary: Color(0xFF18181B),
                textSecondary: Color(0xFF52525B),
                textMuted: Color(0xFF71717A),
                borderSubtle: Color(0xFFE4E4E7),
                borderStrong: Color(0xFFD4D4D8),
                accent: Color(0xFFD97706),
                accentMuted: Color(0xFFB45309),
                accentSubtle: Color(0x1AD97706),
                onAccent: Color(0xFFFFFFFF),
                success: Color(0xFF16A34A),
                warning: Color(0xFFD97706),
                error: Color(0xFFDC2626),
                info: Color(0xFF2563EB),
                selectedSurface: Color(0x1FD97706),
                disabledSurface: Color(0xFFF4F4F5),
                disabledText: Color(0xFFA1A1AA),
                chartPrimary: Color(0xFFD97706),
                chartSecondary: Color(0xFF52525B),
                chartGrid: Color(0xFFE4E4E7),
              ),
      AppThemePreset.forest =>
        isDark
            ? const AppPalette(
                bgPrimary: Color(0xFF0A120E),
                bgSurface: Color(0xFF111D16),
                bgElevated: Color(0xFF182A20),
                bgHover: Color(0xFF21382B),
                textPrimary: Color(0xFFECFDF5),
                textSecondary: Color(0xFFA7F3D0),
                textMuted: Color(0xFF6EE7B7),
                borderSubtle: Color(0xFF1E3A2A),
                borderStrong: Color(0xFF2D543E),
                accent: Color(0xFF34D399),
                accentMuted: Color(0xFF10B981),
                accentSubtle: Color(0x1A34D399),
                onAccent: Color(0xFF022C22),
                success: Color(0xFF34D399),
                warning: Color(0xFFFBBF24),
                error: Color(0xFFF87171),
                info: Color(0xFF38BDF8),
                selectedSurface: Color(0x2634D399),
                disabledSurface: Color(0xFF14221A),
                disabledText: Color(0xFF4B7A62),
                chartPrimary: Color(0xFF34D399),
                chartSecondary: Color(0xFFA7F3D0),
                chartGrid: Color(0xFF1E3A2A),
              )
            : const AppPalette(
                bgPrimary: Color(0xFFF2F7F4),
                bgSurface: Color(0xFFFFFFFF),
                bgElevated: Color(0xFFE6F0EA),
                bgHover: Color(0xFFD1E3D8),
                textPrimary: Color(0xFF0F291E),
                textSecondary: Color(0xFF355948),
                textMuted: Color(0xFF5A7D6C),
                borderSubtle: Color(0xFFD1E3D8),
                borderStrong: Color(0xFFB3D0BE),
                accent: Color(0xFF059669),
                accentMuted: Color(0xFF047857),
                accentSubtle: Color(0x1A059669),
                onAccent: Color(0xFFFFFFFF),
                success: Color(0xFF059669),
                warning: Color(0xFFD97706),
                error: Color(0xFFDC2626),
                info: Color(0xFF2563EB),
                selectedSurface: Color(0x1F059669),
                disabledSurface: Color(0xFFE6F0EA),
                disabledText: Color(0xFF8AA898),
                chartPrimary: Color(0xFF059669),
                chartSecondary: Color(0xFF10B981),
                chartGrid: Color(0xFFD1E3D8),
              ),
      AppThemePreset.ocean =>
        isDark
            ? const AppPalette(
                bgPrimary: Color(0xFF081018),
                bgSurface: Color(0xFF0F1B29),
                bgElevated: Color(0xFF16263A),
                bgHover: Color(0xFF1E344E),
                textPrimary: Color(0xFFF0F9FF),
                textSecondary: Color(0xFFBAE6FD),
                textMuted: Color(0xFF7DD3FC),
                borderSubtle: Color(0xFF1B334D),
                borderStrong: Color(0xFF294A6E),
                accent: Color(0xFF0EA5E9),
                accentMuted: Color(0xFF0284C7),
                accentSubtle: Color(0x1A0EA5E9),
                onAccent: Color(0xFF082F49),
                success: Color(0xFF22C55E),
                warning: Color(0xFFF59E0B),
                error: Color(0xFFF87171),
                info: Color(0xFF38BDF8),
                selectedSurface: Color(0x260EA5E9),
                disabledSurface: Color(0xFF122132),
                disabledText: Color(0xFF4C7294),
                chartPrimary: Color(0xFF0EA5E9),
                chartSecondary: Color(0xFF2DD4BF),
                chartGrid: Color(0xFF1B334D),
              )
            : const AppPalette(
                bgPrimary: Color(0xFFF0F7FF),
                bgSurface: Color(0xFFFFFFFF),
                bgElevated: Color(0xFFE0F2FE),
                bgHover: Color(0xFFBAE6FD),
                textPrimary: Color(0xFF0C2340),
                textSecondary: Color(0xFF2C4D75),
                textMuted: Color(0xFF5678A0),
                borderSubtle: Color(0xFFBAE6FD),
                borderStrong: Color(0xFF7DD3FC),
                accent: Color(0xFF0284C7),
                accentMuted: Color(0xFF0369A1),
                accentSubtle: Color(0x1A0284C7),
                onAccent: Color(0xFFFFFFFF),
                success: Color(0xFF16A34A),
                warning: Color(0xFFD97706),
                error: Color(0xFFDC2626),
                info: Color(0xFF0284C7),
                selectedSurface: Color(0x1F0284C7),
                disabledSurface: Color(0xFFE0F2FE),
                disabledText: Color(0xFF7FA2C9),
                chartPrimary: Color(0xFF0284C7),
                chartSecondary: Color(0xFF0D9488),
                chartGrid: Color(0xFFBAE6FD),
              ),
      AppThemePreset.warmSand =>
        isDark
            ? const AppPalette(
                bgPrimary: Color(0xFF171310),
                bgSurface: Color(0xFF211B17),
                bgElevated: Color(0xFF2C241E),
                bgHover: Color(0xFF382E26),
                textPrimary: Color(0xFFFAF5F0),
                textSecondary: Color(0xFFD6C7B8),
                textMuted: Color(0xFFA89685),
                borderSubtle: Color(0xFF382E26),
                borderStrong: Color(0xFF4D4035),
                accent: Color(0xFFE07A5F),
                accentMuted: Color(0xFFC85A3F),
                accentSubtle: Color(0x1AE07A5F),
                onAccent: Color(0xFFFFFFFF),
                success: Color(0xFF4ADE80),
                warning: Color(0xFFFBBF24),
                error: Color(0xFFF87171),
                info: Color(0xFF60A5FA),
                selectedSurface: Color(0x26E07A5F),
                disabledSurface: Color(0xFF241E19),
                disabledText: Color(0xFF78685A),
                chartPrimary: Color(0xFFE07A5F),
                chartSecondary: Color(0xFF81B29A),
                chartGrid: Color(0xFF382E26),
              )
            : const AppPalette(
                bgPrimary: Color(0xFFFBF8F3),
                bgSurface: Color(0xFFFFFFFF),
                bgElevated: Color(0xFFF3ECE1),
                bgHover: Color(0xFFE8DDD0),
                textPrimary: Color(0xFF2B2118),
                textSecondary: Color(0xFF5E4E3E),
                textMuted: Color(0xFF8C7A68),
                borderSubtle: Color(0xFFE8DDD0),
                borderStrong: Color(0xFFD4C3B0),
                accent: Color(0xFFC85A3F),
                accentMuted: Color(0xFFA8442C),
                accentSubtle: Color(0x1AC85A3F),
                onAccent: Color(0xFFFFFFFF),
                success: Color(0xFF16A34A),
                warning: Color(0xFFD97706),
                error: Color(0xFFDC2626),
                info: Color(0xFF2563EB),
                selectedSurface: Color(0x1FC85A3F),
                disabledSurface: Color(0xFFF3ECE1),
                disabledText: Color(0xFFB09F8E),
                chartPrimary: Color(0xFFC85A3F),
                chartSecondary: Color(0xFF3D7A5A),
                chartGrid: Color(0xFFE8DDD0),
              ),
      AppThemePreset.classic =>
        isDark
            ? const AppPalette(
                bgPrimary: Color(0xFF12110E),
                bgSurface: Color(0xFF1B1915),
                bgElevated: Color(0xFF25221C),
                bgHover: Color(0xFF302C24),
                textPrimary: Color(0xFFF7F4EC),
                textSecondary: Color(0xFFCCC4B4),
                textMuted: Color(0xFF99907E),
                borderSubtle: Color(0xFF302C24),
                borderStrong: Color(0xFF453F34),
                accent: Color(0xFF84A98C),
                accentMuted: Color(0xFF52796F),
                accentSubtle: Color(0x1A84A98C),
                onAccent: Color(0xFF0E1A14),
                success: Color(0xFF4ADE80),
                warning: Color(0xFFFBBF24),
                error: Color(0xFFF87171),
                info: Color(0xFF60A5FA),
                selectedSurface: Color(0x2684A98C),
                disabledSurface: Color(0xFF1F1C17),
                disabledText: Color(0xFF6E6759),
                chartPrimary: Color(0xFF84A98C),
                chartSecondary: Color(0xFFD4A373),
                chartGrid: Color(0xFF302C24),
              )
            : const AppPalette(
                bgPrimary: Color(0xFFF7F5F0),
                bgSurface: Color(0xFFFFFFFF),
                bgElevated: Color(0xFFEDE9DF),
                bgHover: Color(0xFFE0D9CA),
                textPrimary: Color(0xFF1F1D18),
                textSecondary: Color(0xFF524D42),
                textMuted: Color(0xFF7D7667),
                borderSubtle: Color(0xFFE0D9CA),
                borderStrong: Color(0xFFC9C0AE),
                accent: Color(0xFF4F6454),
                accentMuted: Color(0xFF3E5042),
                accentSubtle: Color(0x1A4F6454),
                onAccent: Color(0xFFFFFFFF),
                success: Color(0xFF16A34A),
                warning: Color(0xFFD97706),
                error: Color(0xFFDC2626),
                info: Color(0xFF2563EB),
                selectedSurface: Color(0x1F4F6454),
                disabledSurface: Color(0xFFEDE9DF),
                disabledText: Color(0xFFA39C8E),
                chartPrimary: Color(0xFF4F6454),
                chartSecondary: Color(0xFFB58863),
                chartGrid: Color(0xFFE0D9CA),
              ),
    };
  }

  @override
  AppPalette copyWith({
    Color? bgPrimary,
    Color? bgSurface,
    Color? bgElevated,
    Color? bgHover,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? borderSubtle,
    Color? borderStrong,
    Color? accent,
    Color? accentMuted,
    Color? accentSubtle,
    Color? onAccent,
    Color? success,
    Color? warning,
    Color? error,
    Color? info,
    Color? selectedSurface,
    Color? disabledSurface,
    Color? disabledText,
    Color? chartPrimary,
    Color? chartSecondary,
    Color? chartGrid,
  }) {
    return AppPalette(
      bgPrimary: bgPrimary ?? this.bgPrimary,
      bgSurface: bgSurface ?? this.bgSurface,
      bgElevated: bgElevated ?? this.bgElevated,
      bgHover: bgHover ?? this.bgHover,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      borderSubtle: borderSubtle ?? this.borderSubtle,
      borderStrong: borderStrong ?? this.borderStrong,
      accent: accent ?? this.accent,
      accentMuted: accentMuted ?? this.accentMuted,
      accentSubtle: accentSubtle ?? this.accentSubtle,
      onAccent: onAccent ?? this.onAccent,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      error: error ?? this.error,
      info: info ?? this.info,
      selectedSurface: selectedSurface ?? this.selectedSurface,
      disabledSurface: disabledSurface ?? this.disabledSurface,
      disabledText: disabledText ?? this.disabledText,
      chartPrimary: chartPrimary ?? this.chartPrimary,
      chartSecondary: chartSecondary ?? this.chartSecondary,
      chartGrid: chartGrid ?? this.chartGrid,
    );
  }

  @override
  AppPalette lerp(covariant ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      bgPrimary: Color.lerp(bgPrimary, other.bgPrimary, t)!,
      bgSurface: Color.lerp(bgSurface, other.bgSurface, t)!,
      bgElevated: Color.lerp(bgElevated, other.bgElevated, t)!,
      bgHover: Color.lerp(bgHover, other.bgHover, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      borderSubtle: Color.lerp(borderSubtle, other.borderSubtle, t)!,
      borderStrong: Color.lerp(borderStrong, other.borderStrong, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentMuted: Color.lerp(accentMuted, other.accentMuted, t)!,
      accentSubtle: Color.lerp(accentSubtle, other.accentSubtle, t)!,
      onAccent: Color.lerp(onAccent, other.onAccent, t)!,
      success: Color.lerp(success, other.success, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      error: Color.lerp(error, other.error, t)!,
      info: Color.lerp(info, other.info, t)!,
      selectedSurface: Color.lerp(selectedSurface, other.selectedSurface, t)!,
      disabledSurface: Color.lerp(disabledSurface, other.disabledSurface, t)!,
      disabledText: Color.lerp(disabledText, other.disabledText, t)!,
      chartPrimary: Color.lerp(chartPrimary, other.chartPrimary, t)!,
      chartSecondary: Color.lerp(chartSecondary, other.chartSecondary, t)!,
      chartGrid: Color.lerp(chartGrid, other.chartGrid, t)!,
    );
  }
}

extension AppPaletteContext on BuildContext {
  AppPalette get palette =>
      Theme.of(this).extension<AppPalette>() ??
      AppPalette.resolve(
        AppThemePreset.traceDefault,
        Theme.of(this).brightness,
      );
}
