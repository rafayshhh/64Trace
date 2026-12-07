import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_tokens.dart';
import '../../../data/models/chess_game.dart';
import '../models/game_analysis.dart';
import '../models/game_insights.dart';

/// Compact summary banner at the top of [GameAnalyzerScreen] showing players,
/// result, opening, date, accuracy estimates, and clickable critical moments.
class GameSummaryHeader extends StatelessWidget {
  const GameSummaryHeader({
    super.key,
    required this.game,
    required this.analysis,
    required this.totalHalfMoves,
    required this.onSelectCriticalMoment,
    this.compact = false,
  });

  final ChessGame game;
  final GameAnalysis? analysis;
  final int totalHalfMoves;
  final ValueChanged<int> onSelectCriticalMoment;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final date = game.playedAtUtc?.toLocal();
    final dateLabel = date != null
        ? '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}'
        : 'Unknown date';
    final moments = analysis?.criticalMoments ?? const <CriticalMoment>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: AppSpacing.md,
          runSpacing: AppSpacing.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              '${game.white.username} (${game.white.rating ?? '—'}) vs '
              '${game.black.username} (${game.black.rating ?? '—'})',
              style: compact
                  ? theme.textTheme.titleSmall
                  : theme.textTheme.titleMedium,
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.bgElevated,
                borderRadius: BorderRadius.circular(AppRadii.sm),
                border: Border.all(color: AppColors.borderSubtle),
              ),
              child: Text(
                game.result.pgnNotation,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            if (game.opening != null || game.eco != null)
              Text(
                '${game.eco ?? ''} ${game.opening ?? ''}'.trim(),
                style: theme.textTheme.bodySmall,
              ),
            Text(
              '$dateLabel • ${(totalHalfMoves + 1) ~/ 2} moves',
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppColors.textMuted,
              ),
            ),
            if (analysis != null) ...[
              _AccuracyPill(
                label: 'White Acc',
                value: analysis!.whiteAccuracy,
                disclaimer: analysis!.accuracyDisclaimer,
              ),
              _AccuracyPill(
                label: 'Black Acc',
                value: analysis!.blackAccuracy,
                disclaimer: analysis!.accuracyDisclaimer,
              ),
            ],
          ],
        ),
        if (moments.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.sm),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                Text(
                  'Critical:',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppColors.textMuted,
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                for (final moment in moments.take(6)) ...[
                  ActionChip(
                    visualDensity: VisualDensity.compact,
                    label: Text(
                      '${moment.moveNumber}${moment.playerColor.name == 'white' ? '.' : '...'} ${moment.movePlayed}',
                      style: const TextStyle(fontSize: 11),
                    ),
                    onPressed: () => onSelectCriticalMoment(moment.ply),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _AccuracyPill extends StatelessWidget {
  const _AccuracyPill({
    required this.label,
    required this.value,
    required this.disclaimer,
  });

  final String label;
  final double? value;
  final String disclaimer;

  @override
  Widget build(BuildContext context) {
    final text = value != null ? '${value!.toStringAsFixed(1)}%' : '—';
    return Tooltip(
      message: disclaimer,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          color: AppColors.accentSubtle,
          borderRadius: BorderRadius.circular(AppRadii.sm),
          border: Border.all(
            color: AppColors.accentMuted.withValues(alpha: 0.4),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '$label: $text',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppColors.accent,
              ),
            ),
            const SizedBox(width: 4),
            const Icon(
              Icons.info_outline_rounded,
              size: 12,
              color: AppColors.accent,
            ),
          ],
        ),
      ),
    );
  }
}
