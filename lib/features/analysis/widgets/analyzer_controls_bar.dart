import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_tokens.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../data/models/chess_game.dart';
import '../controllers/analysis_controller.dart';
import '../models/analysis_progress.dart';
import '../models/game_analysis.dart';

/// Compact engine configuration, progress, pause/resume, and cancellation toolbar.
class AnalyzerControlsBar extends ConsumerWidget {
  const AnalyzerControlsBar({
    super.key,
    required this.game,
    required this.savedAnalysis,
    required this.hasCheckpoint,
    this.compact = false,
  });

  final ChessGame game;
  final GameAnalysis? savedAnalysis;
  final bool hasCheckpoint;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(analysisConfigProvider);
    final progress = ref.watch(analysisControllerProvider);
    final controller = ref.read(analysisControllerProvider.notifier);
    final theme = Theme.of(context);

    final isRunningThis = progress.isRunning && progress.gameId == game.id;
    final isPausedThis = progress.isPaused && progress.gameId == game.id;
    final isCancelledThis =
        progress.status == AnalysisStatus.cancelled &&
        progress.gameId == game.id;
    final isErrorThis =
        progress.status == AnalysisStatus.error && progress.gameId == game.id;

    final String statusLabel;
    final bool statusActive;
    if (isRunningThis) {
      statusLabel = progress.status == AnalysisStatus.initializingEngine
          ? 'Initializing'
          : 'Analyzing ${progress.completedPositions}/${progress.totalPositions}';
      statusActive = true;
    } else if (isPausedThis || (!isRunningThis && hasCheckpoint)) {
      statusLabel = 'Paused';
      statusActive = false;
    } else if (isCancelledThis) {
      statusLabel = 'Cancelled';
      statusActive = false;
    } else if (isErrorThis) {
      statusLabel = 'Error';
      statusActive = false;
    } else if (savedAnalysis != null && savedAnalysis!.isComplete) {
      statusLabel = 'Complete (Depth ${savedAnalysis!.configuration.depth})';
      statusActive = true;
    } else if (savedAnalysis != null && !savedAnalysis!.isComplete) {
      statusLabel = 'Incomplete';
      statusActive = false;
    } else {
      statusLabel = 'Not Analyzed';
      statusActive = false;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            StatusBadge(label: statusLabel, isActive: statusActive),
            _CompactParamDropdown<int>(
              label: 'Depth',
              value: config.depth,
              enabled: !progress.isRunning,
              items: const [8, 12, 15],
              itemLabel: (v) => '$v',
              onChanged: (v) =>
                  ref.read(analysisConfigProvider.notifier).state = config
                      .copyWith(depth: v),
            ),
            _CompactParamDropdown<int>(
              label: 'Time',
              value: config.movetimeMs ?? 1200,
              enabled: !progress.isRunning,
              items: const [800, 1200, 2500],
              itemLabel: (v) => '${(v / 1000).toStringAsFixed(1)}s',
              onChanged: (v) =>
                  ref.read(analysisConfigProvider.notifier).state = config
                      .copyWith(movetimeMs: v),
            ),
            _CompactParamDropdown<int>(
              label: 'PV',
              value: config.multiPv,
              enabled: !progress.isRunning,
              items: const [1, 2, 3],
              itemLabel: (v) => '$v',
              onChanged: (v) =>
                  ref.read(analysisConfigProvider.notifier).state = config
                      .copyWith(multiPv: v),
            ),
            if (isRunningThis) ...[
              OutlinedButton.icon(
                onPressed: controller.pauseAnalysis,
                icon: const Icon(Icons.pause_rounded, size: 16),
                label: const Text('Pause'),
              ),
              OutlinedButton.icon(
                onPressed: controller.cancelAnalysis,
                icon: const Icon(Icons.stop_rounded, size: 16),
                label: const Text('Cancel'),
              ),
            ] else ...[
              if (isPausedThis || hasCheckpoint)
                FilledButton.icon(
                  onPressed: progress.isRunning
                      ? null
                      : () => controller.resumeAnalysis(game),
                  icon: const Icon(Icons.play_arrow_rounded, size: 16),
                  label: const Text('Resume Analysis'),
                ),
              if (savedAnalysis != null)
                OutlinedButton.icon(
                  onPressed: progress.isRunning
                      ? null
                      : () =>
                            controller.analyzeGame(game, forceReanalyze: true),
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: const Text('Restart Analysis'),
                )
              else if (!isPausedThis && !hasCheckpoint)
                FilledButton.icon(
                  onPressed: progress.isRunning
                      ? null
                      : () => controller.analyzeGame(game),
                  icon: const Icon(Icons.analytics_outlined, size: 16),
                  label: const Text('Analyze Game'),
                ),
            ],
          ],
        ),
        if (isRunningThis) ...[
          const SizedBox(height: AppSpacing.sm),
          LinearProgressIndicator(
            value: (progress.totalPositions > 0 || progress.totalPlies > 0)
                ? progress.fraction
                : null,
          ),
          const SizedBox(height: 4),
          Text(
            _runningProgressText(progress),
            style: theme.textTheme.bodySmall,
          ),
        ],
        if (isErrorThis && progress.errorMessage != null) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(
            progress.errorMessage!,
            style: theme.textTheme.bodySmall?.copyWith(color: AppColors.error),
          ),
        ],
      ],
    );
  }

  String _runningProgressText(AnalysisProgress progress) {
    if (progress.status == AnalysisStatus.initializingEngine) {
      return 'Initializing local Stockfish 19 engine...';
    }
    final pct = progress.percentageCompleted.toStringAsFixed(0);
    final depthPart = progress.currentDepth > 0
        ? ' • Depth ${progress.currentDepth}'
        : '';
    final etaPart =
        progress.estimatedRemainingTime != null &&
            progress.estimatedRemainingTime!.inSeconds > 0
        ? ' • ~${progress.estimatedRemainingTime!.inSeconds}s left'
        : '';
    final labelPart = progress.currentMoveLabel != null
        ? ' (${progress.currentMoveLabel})'
        : '';
    return 'Analyzing ${progress.completedPositions}/${progress.totalPositions} positions ($pct%)$labelPart$depthPart$etaPart';
  }
}

class _CompactParamDropdown<T> extends StatelessWidget {
  const _CompactParamDropdown({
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
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: AppColors.bgElevated,
        borderRadius: BorderRadius.circular(AppRadii.sm),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          isDense: true,
          value: items.contains(value) ? value : items.first,
          dropdownColor: AppColors.bgElevated,
          items: items
              .map(
                (item) => DropdownMenuItem<T>(
                  value: item,
                  child: Text(
                    '$label: ${itemLabel(item)}',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              )
              .toList(),
          onChanged: enabled
              ? (next) {
                  if (next != null) onChanged(next);
                }
              : null,
        ),
      ),
    );
  }
}
