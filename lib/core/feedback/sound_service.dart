import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/themes/app_theme_controller.dart';

final soundServiceProvider = Provider<SoundService>((ref) {
  final prefs = ref.watch(appThemePreferencesProvider);
  return SoundService(
    enabled: prefs.soundEnabled,
    boardSoundsEnabled: prefs.boardSoundsEnabled,
    uiSoundsEnabled: prefs.uiSoundsEnabled,
  );
});

/// Centralized sound-effects service using Flutter-native system sounds
/// with graceful fallback on unsupported platforms.
class SoundService {
  const SoundService({
    required this.enabled,
    this.boardSoundsEnabled = true,
    this.uiSoundsEnabled = true,
  });

  final bool enabled;
  final bool boardSoundsEnabled;
  final bool uiSoundsEnabled;

  Future<void> playBoardMove() async {
    if (!enabled || !boardSoundsEnabled) return;
    await _playClick();
  }

  Future<void> playUiTap() async {
    if (!enabled || !uiSoundsEnabled) return;
    await _playClick();
  }

  Future<void> playPreview() async {
    if (!enabled) return;
    await _playClick();
  }

  Future<void> _playClick() async {
    try {
      await SystemSound.play(SystemSoundType.click);
    } catch (_) {}
  }
}
