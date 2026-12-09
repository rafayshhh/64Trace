import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';
import '../../core/storage/local_storage_service.dart';
import '../../app/theme/app_palette.dart';
import '../accounts/account_controller.dart';

const String _appThemePrefsKey = 'app_theme_preferences';

@immutable
class AppThemePreferences {
  const AppThemePreferences({
    this.themePreset = AppThemePreset.traceDefault,
    this.themeMode = ThemeMode.dark,
    this.density = InterfaceDensity.comfortable,
    this.reducedMotion = false,
    this.confirmDestructiveActions = true,
    this.onboardingCompleted = false,
    this.hapticsEnabled = true,
    this.soundEnabled = false,
    this.boardSoundsEnabled = true,
    this.uiSoundsEnabled = true,
    this.surfaceTextureEnabled = true,
  });

  final AppThemePreset themePreset;
  final ThemeMode themeMode;
  final InterfaceDensity density;
  final bool reducedMotion;
  final bool confirmDestructiveActions;
  final bool onboardingCompleted;
  final bool hapticsEnabled;
  final bool soundEnabled;
  final bool boardSoundsEnabled;
  final bool uiSoundsEnabled;
  final bool surfaceTextureEnabled;

  AppThemePreferences copyWith({
    AppThemePreset? themePreset,
    ThemeMode? themeMode,
    InterfaceDensity? density,
    bool? reducedMotion,
    bool? confirmDestructiveActions,
    bool? onboardingCompleted,
    bool? hapticsEnabled,
    bool? soundEnabled,
    bool? boardSoundsEnabled,
    bool? uiSoundsEnabled,
    bool? surfaceTextureEnabled,
  }) {
    return AppThemePreferences(
      themePreset: themePreset ?? this.themePreset,
      themeMode: themeMode ?? this.themeMode,
      density: density ?? this.density,
      reducedMotion: reducedMotion ?? this.reducedMotion,
      confirmDestructiveActions:
          confirmDestructiveActions ?? this.confirmDestructiveActions,
      onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
      hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
      soundEnabled: soundEnabled ?? this.soundEnabled,
      boardSoundsEnabled: boardSoundsEnabled ?? this.boardSoundsEnabled,
      uiSoundsEnabled: uiSoundsEnabled ?? this.uiSoundsEnabled,
      surfaceTextureEnabled:
          surfaceTextureEnabled ?? this.surfaceTextureEnabled,
    );
  }

  Map<String, dynamic> toJson() => {
    'themePreset': themePreset.name,
    'themeMode': themeMode.name,
    'density': density.name,
    'reducedMotion': reducedMotion,
    'confirmDestructiveActions': confirmDestructiveActions,
    'onboardingCompleted': onboardingCompleted,
    'hapticsEnabled': hapticsEnabled,
    'soundEnabled': soundEnabled,
    'boardSoundsEnabled': boardSoundsEnabled,
    'uiSoundsEnabled': uiSoundsEnabled,
    'surfaceTextureEnabled': surfaceTextureEnabled,
  };

  factory AppThemePreferences.fromJson(Map<String, dynamic> json) {
    return AppThemePreferences(
      themePreset: AppThemePreset.values.firstWhere(
        (e) => e.name == json['themePreset'],
        orElse: () => AppThemePreset.traceDefault,
      ),
      themeMode: ThemeMode.values.firstWhere(
        (e) => e.name == json['themeMode'],
        orElse: () => ThemeMode.dark,
      ),
      density: InterfaceDensity.values.firstWhere(
        (e) => e.name == json['density'],
        orElse: () => InterfaceDensity.comfortable,
      ),
      reducedMotion: json['reducedMotion'] as bool? ?? false,
      confirmDestructiveActions:
          json['confirmDestructiveActions'] as bool? ?? true,
      onboardingCompleted: json['onboardingCompleted'] as bool? ?? false,
      hapticsEnabled: json['hapticsEnabled'] as bool? ?? true,
      soundEnabled: json['soundEnabled'] as bool? ?? false,
      boardSoundsEnabled: json['boardSoundsEnabled'] as bool? ?? true,
      uiSoundsEnabled: json['uiSoundsEnabled'] as bool? ?? true,
      surfaceTextureEnabled: json['surfaceTextureEnabled'] as bool? ?? true,
    );
  }

  String toJsonString() => jsonEncode(toJson());

  factory AppThemePreferences.fromJsonString(String raw) =>
      AppThemePreferences.fromJson(jsonDecode(raw) as Map<String, dynamic>);
}

final appThemePreferencesProvider =
    StateNotifierProvider<AppThemeController, AppThemePreferences>((ref) {
      ref.watch(localDataRevisionProvider);
      return AppThemeController(ref.watch(localStorageProvider));
    });

class AppThemeController extends StateNotifier<AppThemePreferences> {
  AppThemeController(this._storage) : super(_load(_storage));

  final LocalStorageService _storage;

  static AppThemePreferences _load(LocalStorageService storage) {
    if (!Hive.isBoxOpen(AppConstants.settingsBox)) {
      return const AppThemePreferences();
    }
    final raw = storage.settingsBox.get(_appThemePrefsKey);
    if (raw == null || raw.isEmpty) {
      final legacyMode = storage.settingsBox.get(AppConstants.themeModeKey);
      if (legacyMode != null && legacyMode.isNotEmpty) {
        final mode = ThemeMode.values.firstWhere(
          (e) => e.name == legacyMode,
          orElse: () => ThemeMode.dark,
        );
        return AppThemePreferences(themeMode: mode);
      }
      return const AppThemePreferences();
    }
    try {
      return AppThemePreferences.fromJsonString(raw);
    } catch (_) {
      return const AppThemePreferences();
    }
  }

  Future<void> update(AppThemePreferences next) async {
    state = next;
    if (Hive.isBoxOpen(AppConstants.settingsBox)) {
      await _storage.settingsBox.put(_appThemePrefsKey, next.toJsonString());
    }
  }

  Future<void> setThemePreset(AppThemePreset preset) =>
      update(state.copyWith(themePreset: preset));

  Future<void> setThemeMode(ThemeMode mode) =>
      update(state.copyWith(themeMode: mode));

  Future<void> setDensity(InterfaceDensity density) =>
      update(state.copyWith(density: density));

  Future<void> setReducedMotion(bool value) =>
      update(state.copyWith(reducedMotion: value));

  Future<void> setConfirmDestructiveActions(bool value) =>
      update(state.copyWith(confirmDestructiveActions: value));

  Future<void> setOnboardingCompleted(bool completed) =>
      update(state.copyWith(onboardingCompleted: completed));

  Future<void> setHapticsEnabled(bool value) =>
      update(state.copyWith(hapticsEnabled: value));

  Future<void> setSoundEnabled(bool value) =>
      update(state.copyWith(soundEnabled: value));

  Future<void> setBoardSoundsEnabled(bool value) =>
      update(state.copyWith(boardSoundsEnabled: value));

  Future<void> setUiSoundsEnabled(bool value) =>
      update(state.copyWith(uiSoundsEnabled: value));

  Future<void> setSurfaceTextureEnabled(bool value) =>
      update(state.copyWith(surfaceTextureEnabled: value));

  Future<void> resetToDefaults() => update(
    AppThemePreferences(onboardingCompleted: state.onboardingCompleted),
  );
}
