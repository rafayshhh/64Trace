import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trace64/app/theme/app_palette.dart';
import 'package:trace64/core/constants/app_constants.dart';
import 'package:trace64/core/storage/local_storage_service.dart';
import 'package:trace64/features/accounts/account_controller.dart';
import 'package:trace64/features/themes/app_theme_controller.dart';

void main() {
  late Directory tempDir;
  late LocalStorageService storage;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('trace64_app_theme_test_');
    Hive.init(tempDir.path);
    await Hive.openBox<String>(AppConstants.settingsBox);
    storage = LocalStorageService();
  });

  tearDown(() async {
    await Hive.close();
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('AppThemePreferences serializes and persists all 7 themes', () async {
    final container = ProviderContainer(
      overrides: [localStorageProvider.overrideWithValue(storage)],
    );
    addTearDown(container.dispose);

    final controller = container.read(appThemePreferencesProvider.notifier);
    expect(
      container.read(appThemePreferencesProvider).themePreset,
      AppThemePreset.traceDefault,
    );

    for (final preset in AppThemePreset.values) {
      await controller.setThemePreset(preset);
      expect(container.read(appThemePreferencesProvider).themePreset, preset);
    }

    await controller.setThemeMode(ThemeMode.light);
    await controller.setDensity(InterfaceDensity.compact);
    await controller.setReducedMotion(true);
    await controller.setOnboardingCompleted(true);

    // Reload from Hive in a fresh container
    final container2 = ProviderContainer(
      overrides: [localStorageProvider.overrideWithValue(storage)],
    );
    addTearDown(container2.dispose);

    final restored = container2.read(appThemePreferencesProvider);
    expect(restored.themePreset, AppThemePreset.classic);
    expect(restored.themeMode, ThemeMode.light);
    expect(restored.density, InterfaceDensity.compact);
    expect(restored.reducedMotion, isTrue);
    expect(restored.onboardingCompleted, isTrue);
  });

  test('AppThemeController migrates legacy theme_mode key safely', () async {
    await storage.settingsBox.put(AppConstants.themeModeKey, 'light');
    final container = ProviderContainer(
      overrides: [localStorageProvider.overrideWithValue(storage)],
    );
    addTearDown(container.dispose);

    final prefs = container.read(appThemePreferencesProvider);
    expect(prefs.themeMode, ThemeMode.light);
    expect(prefs.themePreset, AppThemePreset.traceDefault);
  });
}
