import 'package:dartchess_webok/dartchess_webok.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_tokens.dart';
import '../controllers/analyzer_session_controller.dart';
import '../models/game_position.dart';
import '../models/move_analysis.dart';
import '../models/move_classification.dart';
import 'evaluation_bar.dart';
import 'move_classification_badge.dart';

/// Displays detailed engine evaluation metrics, evidence badges, grounded
/// explanation, and interactive best-move variation exploration controls.
class MoveDetailsPanel extends StatelessWidget {
  const MoveDetailsPanel({
    super.key,
    required this.session,
    required this.selectedMoveAnalysis,
    required this.selectedPosition,
    required this.onExploreVariation,
    required this.onStepVariationBackward,
    required this.onStepVariationForward,
    required this.onExitVariation,
  });

  final AnalyzerSessionState session;
  final MoveAnalysis? selectedMoveAnalysis;
  final GamePosition? selectedPosition;
  final VoidCallback onExploreVariation;
  final VoidCallback onStepVariationBackward;
  final VoidCallback onStepVariationForward;
  final VoidCallback onExitVariation;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final move = selectedMoveAnalysis;
    final pos = selectedPosition;

    if (session.isExploringVariation) {
      return _buildVariationExplorer(context, theme);
    }

    if (pos == null || pos.isInitial || move == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Move Details', style: theme.textTheme.titleSmall),
          const SizedBox(height: AppSpacing.xs),
          Text(
            pos?.isInitial == true
                ? 'Initial board position before move 1. Select any move to inspect its evaluation, explanation, and best continuation.'
                : 'Select an analyzed move to inspect its evaluation delta, explanation, and engine continuation.',
            style: theme.textTheme.bodySmall,
          ),
        ],
      );
    }

    final evalBefore = EvaluationBar.formatLabel(move.evalBefore);
    final evalAfter = EvaluationBar.formatLabel(move.evalAfter);
    final evidence = _supportingEvidence(move);
    final pvSan = _pvToSan(
      move.fenBefore,
      move.principalVariation.isNotEmpty
          ? move.principalVariation
          : (move.bestMoveUci != null ? [move.bestMoveUci!] : const []),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(pos.moveLabel, style: theme.textTheme.titleMedium),
            MoveClassificationBadge(
              classification: move.classification,
              compact: false,
            ),
            if (move.analysisDepth > 0)
              Text(
                'Depth ${move.analysisDepth}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppColors.textMuted,
                ),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.md,
          runSpacing: AppSpacing.xs,
          children: [
            _MetricChip(label: 'Before', value: evalBefore),
            _MetricChip(label: 'After', value: evalAfter),
            if (move.centipawnLoss != null)
              _MetricChip(label: 'CP Loss', value: '-${move.centipawnLoss} cp'),
            if (move.bestMoveSan != null)
              _MetricChip(
                label: 'Best',
                value: move.bestMoveSan!,
                highlight: move.bestMoveUci == move.playedMoveUci,
              ),
          ],
        ),
        if (evidence.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: evidence
                .map(
                  (e) => Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.bgElevated,
                      borderRadius: BorderRadius.circular(AppRadii.sm),
                      border: Border.all(color: AppColors.borderSubtle),
                    ),
                    child: Text(
                      e,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
        ],
        if (move.explanation != null && move.explanation!.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            move.explanation!,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: AppColors.textPrimary,
            ),
          ),
        ],
        if (pvSan.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: AppColors.bgElevated,
              borderRadius: BorderRadius.circular(AppRadii.sm),
              border: Border.all(color: AppColors.borderSubtle),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Engine Line',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppColors.textMuted,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  pvSan.take(10).join(' '),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                OutlinedButton.icon(
                  onPressed: onExploreVariation,
                  icon: const Icon(Icons.alt_route_rounded, size: 16),
                  label: const Text('Explore Line'),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildVariationExplorer(BuildContext context, ThemeData theme) {
    final pvSan = session.variationMovesSan;
    final activeIdx = session.variationPlyIndex;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.info.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppRadii.sm),
        border: Border.all(color: AppColors.info.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.alt_route_rounded,
                    size: 18,
                    color: AppColors.info,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Flexible(
                    child: Text(
                      'Engine Variation (Ply $activeIdx/${pvSan.length})',
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: AppColors.info,
                      ),
                    ),
                  ),
                ],
              ),
              TextButton.icon(
                onPressed: onExitVariation,
                icon: const Icon(Icons.undo_rounded, size: 16),
                label: const Text('Return to Game'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              for (var i = 0; i < pvSan.length; i++)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: (i + 1) == activeIdx
                        ? AppColors.info.withValues(alpha: 0.25)
                        : AppColors.bgElevated,
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(
                      color: (i + 1) == activeIdx
                          ? AppColors.info
                          : AppColors.borderSubtle,
                    ),
                  ),
                  child: Text(
                    pvSan[i],
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 12,
                      fontWeight: (i + 1) == activeIdx
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              OutlinedButton.icon(
                onPressed: session.canGoBack ? onStepVariationBackward : null,
                icon: const Icon(Icons.chevron_left_rounded, size: 18),
                label: const Text('Prev Ply'),
              ),
              OutlinedButton.icon(
                onPressed: session.canGoForward ? onStepVariationForward : null,
                icon: const Icon(Icons.chevron_right_rounded, size: 18),
                label: const Text('Next Ply'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  List<String> _supportingEvidence(MoveAnalysis move) {
    final items = <String>[];
    if (move.classification == MoveClassification.forced) {
      items.add('Single legal move in position');
    }
    if (move.classification == MoveClassification.brilliant) {
      items.add('Material sacrifice preserving top eval');
    }
    if (move.classification == MoveClassification.great) {
      if (move.alternatives.length >= 2) {
        items.add('Clear MultiPV gap above #2 line');
      } else {
        items.add('Critical saving resource');
      }
    }
    if (move.forcedMateAvailable) {
      items.add(
        move.forcedMateMissed
            ? 'Forced mate sequence was missed'
            : 'Forced mate sequence detected',
      );
    }
    if (move.outcomeProspectChanged) {
      items.add('Shifted game outcome prospects');
    }
    return items;
  }

  List<String> _pvToSan(String fenBefore, List<String> uciMoves) {
    if (uciMoves.isEmpty) return const [];
    try {
      var pos = Position.setupPosition(Rule.chess, Setup.parseFen(fenBefore));
      final sans = <String>[];
      for (final raw in uciMoves) {
        final move = Move.fromUci(raw);
        if (move == null || !pos.isLegal(move)) break;
        final (nextPos, san) = pos.makeSan(move);
        sans.add(san);
        pos = nextPos;
      }
      return sans;
    } catch (_) {
      return uciMoves;
    }
  }
}

class _MetricChip extends StatelessWidget {
  const _MetricChip({
    required this.label,
    required this.value,
    this.highlight = false,
  });

  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: highlight ? AppColors.accentSubtle : AppColors.bgElevated,
        borderRadius: BorderRadius.circular(AppRadii.sm),
        border: Border.all(
          color: highlight ? AppColors.accent : AppColors.borderSubtle,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$label: ',
            style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: highlight ? AppColors.accent : AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
