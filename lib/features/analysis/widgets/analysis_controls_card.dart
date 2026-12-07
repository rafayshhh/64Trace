import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_tokens.dart';
import '../../../core/widgets/app_card.dart';
import '../../../data/models/chess_game.dart';
import '../controllers/analysis_controller.dart';
import '../models/analysis_progress.dart';
import '../models/game_analysis.dart';

class AnalysisControlsCard extends ConsumerWidget {
  const AnalysisControlsCard({
    super.key,
    required this.game,
    required this.savedAnalysis,
  });

  final ChessGame game;
  final GameAnalysis? savedAnalysis;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(analysisConfigProvider);
    final progress = ref.watch(analysisControllerProvider);
    final controller = ref.read(analysisControllerProvider.notifier);
    final theme = Theme.of(context);
    final isRunningForThisGame =
        progress.isRunning && progress.gameId == game.id;
    final hasErrorForThisGame =
        progress.status == AnalysisStatus.error && progress.gameId == game.id;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.analytics_outlined,
                color: AppColors.accent,
                size: 20,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'Game Analyzer (Local Stockfish)',
                  style: theme.textTheme.titleMedium,
                ),
              ),
              if (isRunningForThisGame)
                OutlinedButton.icon(
                  onPressed: controller.cancelAnalysis,
                  icon: const Icon(Icons.stop_rounded, size: 18),
                  label: const Text('Cancel'),
                )
              else
                FilledButton.icon(
                  onPressed: progress.isRunning
                      ? null
                      : () => controller.analyzeGame(
                          game,
                          forceReanalyze: savedAnalysis != null,
                        ),
                  icon: Icon(
                    savedAnalysis != null
                        ? Icons.refresh_rounded
                        : Icons.play_arrow_rounded,
                    size: 18,
                  ),
                  label: Text(
                    savedAnalysis != null ? 'Re-analyze' : 'Analyze Game',
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.sm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _DropdownParam<int>(
                label: 'Depth',
                value: config.depth,
                enabled: !progress.isRunning,
                items: const [8, 12, 15],
                itemLabel: (v) => 'Depth $v',
                onChanged: (v) =>
                    ref.read(analysisConfigProvider.notifier).state = config
                        .copyWith(depth: v),
              ),
              _DropdownParam<int>(
                label: 'Time/move',
                value: config.movetimeMs ?? 1200,
                enabled: !progress.isRunning,
                items: const [800, 1200, 2500],
                itemLabel: (v) => '${(v / 1000).toStringAsFixed(1)}s',
                onChanged: (v) =>
                    ref.read(analysisConfigProvider.notifier).state = config
                        .copyWith(movetimeMs: v),
              ),
              _DropdownParam<int>(
                label: 'Lines',
                value: config.multiPv,
                enabled: !progress.isRunning,
                items: const [1, 2, 3],
                itemLabel: (v) => 'MultiPV $v',
                onChanged: (v) =>
                    ref.read(analysisConfigProvider.notifier).state = config
                        .copyWith(multiPv: v),
              ),
            ],
          ),
          if (isRunningForThisGame) ...[
            const SizedBox(height: AppSpacing.md),
            LinearProgressIndicator(
              value: progress.totalPlies > 0 ? progress.fraction : null,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              progress.status == AnalysisStatus.initializingEngine
                  ? 'Initializing local Stockfish engine...'
                  : 'Analyzing ply ${progress.currentPly}/${progress.totalPlies}'
                        '${progress.currentMoveLabel != null ? ' (${progress.currentMoveLabel})' : ''}...',
              style: theme.textTheme.bodySmall,
            ),
          ],
          if (hasErrorForThisGame && progress.errorMessage != null) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              progress.errorMessage!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppColors.error,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DropdownParam<T> extends StatelessWidget {
  const _DropdownParam({
    required this.label,
    required this.value,
    required this.enabled,
    required this.items,
    required this.itemLabel,
    required this.onChanged,
  });

  final String label;
  final T value;
  final bool enabled;
  final List<T> items;
  final String Function(T) itemLabel;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownButton<T>(
      value: items.contains(value) ? value : items.first,
      dropdownColor: AppColors.bgElevated,
      items: items
          .map(
            (item) => DropdownMenuItem<T>(
              value: item,
              child: Text('$label: ${itemLabel(item)}'),
            ),
          )
          .toList(),
      onChanged: enabled
          ? (next) {
              if (next != null) onChanged(next);
            }
          : null,
    );
  }
}
