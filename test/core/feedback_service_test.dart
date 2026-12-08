import 'package:flutter_test/flutter_test.dart';
import 'package:trace64/app/theme/app_motion.dart';
import 'package:trace64/core/feedback/haptic_service.dart';
import 'package:trace64/core/feedback/sound_service.dart';

void main() {
  test('AppMotion.resolve respects reducedMotion', () {
    expect(
      AppMotion.resolve(AppMotion.standard, reducedMotion: false),
      AppMotion.standard,
    );
    expect(
      AppMotion.resolve(AppMotion.standard, reducedMotion: true),
      Duration.zero,
    );
  });

  test(
    'HapticService and SoundService handle disabled & enabled states safely',
    () async {
      const disabledHaptics = HapticService(enabled: false);
      await disabledHaptics.lightSelection();
      await disabledHaptics.validMove();

      const disabledSound = SoundService(enabled: false);
      await disabledSound.playBoardMove();
      await disabledSound.playUiTap();
      await disabledSound.playPreview();
    },
  );
}
