import 'package:dartchess_webok/dartchess_webok.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_palette.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/feedback/haptic_service.dart';
import '../../core/feedback/sound_service.dart';
import '../../core/widgets/app_card.dart';
import '../analysis/widgets/chess_piece_painter.dart';
import '../analysis/widgets/chessboard_widget.dart';
import 'app_theme_controller.dart';
import 'board_theme.dart';
import 'theme_preferences_controller.dart';

class BoardThemeScreen extends ConsumerWidget {
  const BoardThemeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final themePrefs = ref.watch(appThemePreferencesProvider);
    final themeController = ref.read(appThemePreferencesProvider.notifier);
    final boardCustom = ref.watch(boardCustomizationProvider);
    final boardController = ref.read(boardCustomizationProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Themes & Customization'),
        actions: [
          TextButton.icon(
            onPressed: () async {
              await themeController.resetToDefaults();
              await boardController.update(const BoardCustomization());
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Restored default theme and board settings.'),
                  ),
                );
              }
            },
            icon: const Icon(Icons.restart_alt_rounded, size: 18),
            label: const Text('Reset'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          // 1. Appearance Mode
          Text(
            'Appearance Mode',
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Choose how 64Trace adapts to your device brightness.',
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: palette.textSecondary),
          ),
          const SizedBox(height: AppSpacing.md),
          SegmentedButton<ThemeMode>(
            segments: const [
              ButtonSegment(
                value: ThemeMode.light,
                icon: Icon(Icons.light_mode_outlined, size: 18),
                label: Text('Light'),
              ),
              ButtonSegment(
                value: ThemeMode.dark,
                icon: Icon(Icons.dark_mode_outlined, size: 18),
                label: Text('Dark'),
              ),
              ButtonSegment(
                value: ThemeMode.system,
                icon: Icon(Icons.brightness_auto_outlined, size: 18),
                label: Text('System'),
              ),
            ],
            selected: {themePrefs.themeMode},
            onSelectionChanged: (values) {
              if (values.isNotEmpty) {
                themeController.setThemeMode(values.first);
              }
            },
          ),
          const SizedBox(height: AppSpacing.xl),

          // 2. Application Color Themes
          Text(
            'Application Theme',
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Applies immediately across all screens, charts, and dialogs.',
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: palette.textSecondary),
          ),
          const SizedBox(height: AppSpacing.md),
          LayoutBuilder(
            builder: (context, constraints) {
              final crossAxisCount = constraints.maxWidth > 700
                  ? 3
                  : (constraints.maxWidth > 420 ? 2 : 1);
              return GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: crossAxisCount,
                  mainAxisSpacing: AppSpacing.md,
                  crossAxisSpacing: AppSpacing.md,
                  childAspectRatio: crossAxisCount == 1 ? 3.2 : 1.75,
                ),
                itemCount: AppThemePreset.values.length,
                itemBuilder: (context, index) {
                  final preset = AppThemePreset.values[index];
                  final isSelected = themePrefs.themePreset == preset;
                  final previewPalette = AppPalette.resolve(
                    preset,
                    Theme.of(context).brightness,
                  );
                  return _ThemePreviewCard(
                    preset: preset,
                    previewPalette: previewPalette,
                    isSelected: isSelected,
                    onTap: () => themeController.setThemePreset(preset),
                  );
                },
              );
            },
          ),
          const SizedBox(height: AppSpacing.xl),

          // 3. Live Board Preview
          Text(
            'Chessboard & Pieces',
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Live preview — changes apply to Analysis, Training, and Explorer.',
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: palette.textSecondary),
          ),
          const SizedBox(height: AppSpacing.md),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 320),
              child: ChessboardWidget(
                fen: 'r1bqkb1r/pppp1ppp/2n2n2/4p3/2B1P3/5N2/PPPP1PPP/RNBQK2R w KQkq - 4 4',
                lastMoveUci: 'f1c4',
                boardTheme: boardCustom.boardTheme,
                pieceTheme: boardCustom.pieceTheme,
                showCoordinates: boardCustom.showCoordinates,
                showLegalMoves: boardCustom.showLegalMoves,
                highlightLastMove: boardCustom.highlightLastMove,
                highlightSelectedSquare: boardCustom.highlightSelectedSquare,
                animatePieces: boardCustom.animatePieces,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),

          // 4. Board Theme Presets (10)
          Text(
            'Board Theme',
            style: Theme.of(context).textTheme.titleSmall
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: BoardThemePreset.values.map((preset) {
              final selected = boardCustom.boardTheme == preset;
              return InkWell(
                onTap: () => boardController.update(
                  boardCustom.copyWith(boardTheme: preset),
                ),
                borderRadius: BorderRadius.circular(AppRadii.md),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  width: 108,
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: palette.bgSurface,
                    borderRadius: BorderRadius.circular(AppRadii.md),
                    border: Border.all(
                      color: selected ? palette.accent : palette.borderSubtle,
                      width: selected ? 2 : 1,
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: SizedBox(
                          width: 48,
                          height: 48,
                          child: Column(
                            children: [
                              Expanded(
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Container(
                                        color: preset.lightSquare,
                                        child: Center(
                                          child: ChessPieceWidget(
                                            piece: const Piece(
                                              color: Side.white,
                                              role: Role.knight,
                                            ),
                                            size: 18,
                                            pieceTheme: boardCustom.pieceTheme,
                                          ),
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      child: Container(
                                        color: preset.darkSquare,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Expanded(
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Container(
                                        color: preset.darkSquare,
                                      ),
                                    ),
                                    Expanded(
                                      child: Container(
                                        color: preset.lightSquare,
                                        child: Center(
                                          child: ChessPieceWidget(
                                            piece: const Piece(
                                              color: Side.black,
                                              role: Role.king,
                                            ),
                                            size: 18,
                                            pieceTheme: boardCustom.pieceTheme,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        preset.displayName,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          fontWeight: selected
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: selected
                              ? palette.accent
                              : palette.textPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: AppSpacing.lg),

          // 5. Piece Styles (7)
          Text(
            'Piece Style',
            style: Theme.of(context).textTheme.titleSmall
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: PieceThemePreset.values.map((preset) {
              final selected = boardCustom.pieceTheme == preset;
              return InkWell(
                onTap: () => boardController.update(
                  boardCustom.copyWith(pieceTheme: preset),
                ),
                borderRadius: BorderRadius.circular(AppRadii.md),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  width: 118,
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: palette.bgSurface,
                    borderRadius: BorderRadius.circular(AppRadii.md),
                    border: Border.all(
                      color: selected ? palette.accent : palette.borderSubtle,
                      width: selected ? 2 : 1,
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          ChessPieceWidget(
                            piece: const Piece(
                              color: Side.white,
                              role: Role.knight,
                            ),
                            size: 26,
                            pieceTheme: preset,
                          ),
                          const SizedBox(width: 4),
                          ChessPieceWidget(
                            piece: const Piece(
                              color: Side.black,
                              role: Role.queen,
                            ),
                            size: 26,
                            pieceTheme: preset,
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        preset.displayName,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          fontWeight: selected
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: selected
                              ? palette.accent
                              : palette.textPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: AppSpacing.xl),

          // 6. Board Display Preferences
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Board Display Preferences',
                  style: Theme.of(context).textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: AppSpacing.sm),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Show Coordinates'),
                  subtitle: const Text(
                    'Display rank (1–8) and file (a–h) labels',
                  ),
                  value: boardCustom.showCoordinates,
                  onChanged: (v) => boardController.update(
                    boardCustom.copyWith(showCoordinates: v),
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Show Legal-Move Indicators'),
                  subtitle: const Text(
                    'Display subtle dots on valid destination squares',
                  ),
                  value: boardCustom.showLegalMoves,
                  onChanged: (v) => boardController.update(
                    boardCustom.copyWith(showLegalMoves: v),
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Highlight Last Move'),
                  subtitle: const Text(
                    'Tint origin and destination squares of the previous move',
                  ),
                  value: boardCustom.highlightLastMove,
                  onChanged: (v) => boardController.update(
                    boardCustom.copyWith(highlightLastMove: v),
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Animate Piece Movement'),
                  subtitle: const Text(
                    'Smooth transitions when stepping through moves',
                  ),
                  value: boardCustom.animatePieces,
                  onChanged: (v) => boardController.update(
                    boardCustom.copyWith(animatePieces: v),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),

          // 7. Interface & Accessibility
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Interface & Accessibility',
                  style: Theme.of(context).textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: AppSpacing.sm),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Interface Density'),
                  subtitle: Text(themePrefs.density.displayName),
                  trailing: SegmentedButton<InterfaceDensity>(
                    segments: const [
                      ButtonSegment(
                        value: InterfaceDensity.comfortable,
                        label: Text('Comfortable'),
                      ),
                      ButtonSegment(
                        value: InterfaceDensity.compact,
                        label: Text('Compact'),
                      ),
                    ],
                    selected: {themePrefs.density},
                    onSelectionChanged: (values) {
                      if (values.isNotEmpty) {
                        themeController.setDensity(values.first);
                      }
                    },
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Reduced Motion'),
                  subtitle: const Text('Minimize page and UI transitions'),
                  value: themePrefs.reducedMotion,
                  onChanged: themeController.setReducedMotion,
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Confirm Destructive Actions'),
                  subtitle: const Text(
                    'Ask before clearing local data or disconnecting accounts',
                  ),
                  value: themePrefs.confirmDestructiveActions,
                  onChanged: themeController.setConfirmDestructiveActions,
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Subtle Surface Texture'),
                  subtitle: const Text(
                    'Add restrained depth to cards and panels',
                  ),
                  value: themePrefs.surfaceTextureEnabled,
                  onChanged: themeController.setSurfaceTextureEnabled,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),

          // 8. Haptics & Sound
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Haptics & Sound',
                  style: Theme.of(context).textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: AppSpacing.sm),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Haptic Feedback'),
                  subtitle: const Text(
                    'Subtle tactile response on piece selection and moves',
                  ),
                  value: themePrefs.hapticsEnabled,
                  onChanged: (v) async {
                    await themeController.setHapticsEnabled(v);
                    if (v) {
                      await ref.read(hapticServiceProvider).lightSelection();
                    }
                  },
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Sound Effects'),
                  subtitle: const Text(
                    'Restrained system audio for moves and UI actions',
                  ),
                  value: themePrefs.soundEnabled,
                  onChanged: themeController.setSoundEnabled,
                ),
                if (themePrefs.soundEnabled) ...[
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Chessboard Sounds'),
                    value: themePrefs.boardSoundsEnabled,
                    onChanged: themeController.setBoardSoundsEnabled,
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Interface Sounds'),
                    value: themePrefs.uiSoundsEnabled,
                    onChanged: themeController.setUiSoundsEnabled,
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton.icon(
                      onPressed: () =>
                          ref.read(soundServiceProvider).playPreview(),
                      icon: const Icon(Icons.volume_up_outlined, size: 18),
                      label: const Text('Preview Sound'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ThemePreviewCard extends StatelessWidget {
  const _ThemePreviewCard({
    required this.preset,
    required this.previewPalette,
    required this.isSelected,
    required this.onTap,
  });

  final AppThemePreset preset;
  final AppPalette previewPalette;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadii.md),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: previewPalette.bgSurface,
          borderRadius: BorderRadius.circular(AppRadii.md),
          border: Border.all(
            color: isSelected
                ? previewPalette.accent
                : previewPalette.borderSubtle,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    preset.displayName,
                    style: TextStyle(
                      color: previewPalette.textPrimary,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (isSelected)
                  Icon(
                    Icons.check_circle_rounded,
                    color: previewPalette.accent,
                    size: 18,
                  ),
              ],
            ),
            Text(
              preset.description,
              style: TextStyle(
                color: previewPalette.textSecondary,
                fontSize: 12,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Row(
              children: [
                _Swatch(color: previewPalette.bgPrimary),
                const SizedBox(width: 6),
                _Swatch(color: previewPalette.bgElevated),
                const SizedBox(width: 6),
                _Swatch(color: previewPalette.accent),
                const SizedBox(width: 6),
                _Swatch(color: previewPalette.textPrimary),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 18,
      height: 18,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.black26, width: 0.5),
      ),
    );
  }
}
