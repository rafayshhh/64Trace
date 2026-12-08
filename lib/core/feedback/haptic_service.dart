import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/themes/app_theme_controller.dart';

final hapticServiceProvider = Provider<HapticService>((ref) {
  final enabled = ref.watch(
    appThemePreferencesProvider.select((p) => p.hapticsEnabled),
  );
  return HapticService(enabled: enabled);
});

/// Centralized haptic feedback service respecting user preferences and platform support.
class HapticService {
  const HapticService({required this.enabled});

  final bool enabled;

  Future<void> lightSelection() async {
    if (!enabled) return;
    try {
      await HapticFeedback.selectionClick();
    } catch (_) {}
  }

  Future<void> buttonTap() async {
    if (!enabled) return;
    try {
      await HapticFeedback.lightImpact();
    } catch (_) {}
  }

  Future<void> pieceSelect() async {
    if (!enabled) return;
    try {
      await HapticFeedback.selectionClick();
    } catch (_) {}
  }

  Future<void> validMove() async {
    if (!enabled) return;
    try {
      await HapticFeedback.mediumImpact();
    } catch (_) {}
  }

  Future<void> invalidMove() async {
    if (!enabled) return;
    try {
      await HapticFeedback.heavyImpact();
    } catch (_) {}
  }

  Future<void> success() async {
    if (!enabled) return;
    try {
      await HapticFeedback.lightImpact();
    } catch (_) {}
  }

  Future<void> error() async {
    if (!enabled) return;
    try {
      await HapticFeedback.vibrate();
    } catch (_) {}
  }
}
