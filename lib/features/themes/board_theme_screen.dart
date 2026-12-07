import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routing/app_router.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/widgets/app_card.dart';
import '../analysis/widgets/chessboard_widget.dart';
import 'board_theme.dart';
import 'theme_preferences_controller.dart';

class BoardThemeScreen extends ConsumerWidget {
  const BoardThemeScreen({super.key});

  static const _previewFen =
      'r1bqkbnr/pppp1ppp/2n5/4p3/2B1P3/5N2/PPPP1PPP/RNBQK2R b KQkq - 3 3';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final custom = ref.watch(boardCustomizationProvider);
    final ctrl = ref.read(boardCustomizationProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go(AppRoutes.settings),
        ),
        title: const Text('Board & Piece Themes'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.xl),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 340),
              child: ChessboardWidget(
                fen: _previewFen,
                lastMoveUci: 'f1c4',
                boardTheme: custom.boardTheme,
                showCoordinates: custom.showCoordinates,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Board Theme', style: theme.textTheme.titleLarge),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: BoardThemePreset.values.map((preset) {
                    return ChoiceChip(
                      label: Text(preset.displayName),
                      selected: custom.boardTheme == preset,
                      onSelected: (_) =>
                          ctrl.update(custom.copyWith(boardTheme: preset)),
                    );
                  }).toList(),
                ),
                const SizedBox(height: AppSpacing.lg),
                Text('Piece Style', style: theme.textTheme.titleLarge),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: PieceThemePreset.values.map((preset) {
                    return ChoiceChip(
                      label: Text(preset.displayName),
                      selected: custom.pieceTheme == preset,
                      onSelected: (_) =>
                          ctrl.update(custom.copyWith(pieceTheme: preset)),
                    );
                  }).toList(),
                ),
                const SizedBox(height: AppSpacing.md),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Show Board Coordinates'),
                  value: custom.showCoordinates,
                  onChanged: (v) =>
                      ctrl.update(custom.copyWith(showCoordinates: v)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
