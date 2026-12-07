import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_tokens.dart';
import '../../../core/widgets/app_card.dart';
import '../../../data/models/game_result.dart';
import '../models/game_analysis.dart';
import '../models/move_analysis.dart';
import '../models/move_classification.dart';
import '../models/position_evaluation.dart';

class AnalysisResultsCard extends StatelessWidget {
  const AnalysisResultsCard({super.key, required this.analysis});

  final GameAnalysis analysis;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final whiteCounts = analysis.classificationCountsFor(PlayerColor.white);
    final blackCounts = analysis.classificationCountsFor(PlayerColor.black);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Analysis Summary', style: theme.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.xs),
          Text(
            '${analysis.engineName} (v${analysis.engineVersion}) • '
            'Depth ${analysis.configuration.depth} • '
            'MultiPV ${analysis.configuration.multiPv} • '
            '${analysis.moves.length} plies',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.lg,
            runSpacing: AppSpacing.sm,
            children: [
              _AcplStat(
                label: 'White Avg CP Loss',
                value: analysis.whiteAvgCpLoss,
              ),
              _AcplStat(
                label: 'Black Avg CP Loss',
                value: analysis.blackAvgCpLoss,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          _ClassificationSummaryRow(sideLabel: 'White', counts: whiteCounts),
          const SizedBox(height: AppSpacing.xs),
          _ClassificationSummaryRow(sideLabel: 'Black', counts: blackCounts),
          const SizedBox(height: AppSpacing.md),
          const Divider(),
          const SizedBox(height: AppSpacing.sm),
          Text('Move Evaluations', style: theme.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: analysis.moves.length,
            separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.xs),
            itemBuilder: (context, index) =>
                _MoveRow(move: analysis.moves[index]),
          ),
        ],
      ),
    );
  }
}

class _AcplStat extends StatelessWidget {
  const _AcplStat({required this.label, required this.value});

  final String label;
  final double? value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 2),
        Text(
          value != null ? '${value!.toStringAsFixed(1)} cp' : '—',
          style: Theme.of(context).textTheme.titleMedium,
        ),
      ],
    );
  }
}

class _ClassificationSummaryRow extends StatelessWidget {
  const _ClassificationSummaryRow({
    required this.sideLabel,
    required this.counts,
  });

  final String sideLabel;
  final Map<MoveClassification, int> counts;

  @override
  Widget build(BuildContext context) {
    final parts = MoveClassification.values
        .where((c) => (counts[c] ?? 0) > 0)
        .map((c) => '${c.displayName}: ${counts[c]}')
        .toList();
    return Text(
      '$sideLabel: ${parts.isEmpty ? 'None' : parts.join(' • ')}',
      style: Theme.of(context).textTheme.bodySmall,
    );
  }
}

class _MoveRow extends StatelessWidget {
  const _MoveRow({required this.move});

  final MoveAnalysis move;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final prefix = move.side == PlayerColor.white
        ? '${move.moveNumber}.'
        : '${move.moveNumber}...';
    final evalText = _formatEval(move.evalAfter);
    final bestSuffix =
        move.bestMoveSan != null &&
            move.bestMoveUci != null &&
            move.bestMoveUci != move.playedMoveUci
        ? ' • Best: ${move.bestMoveSan}'
        : '';

    return Row(
      children: [
        SizedBox(
          width: 96,
          child: Text(
            '$prefix ${move.playedMoveSan}',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w600,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        Expanded(
          child: Text(
            '${move.classification.displayName}'
            '${move.centipawnLoss != null ? ' (-${move.centipawnLoss} cp)' : ''}'
            '$bestSuffix',
            style: theme.textTheme.bodySmall?.copyWith(
              color: _colorFor(move.classification),
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Text(evalText, style: theme.textTheme.bodySmall),
      ],
    );
  }

  String _formatEval(PositionEvaluation eval) {
    if (eval.matedSide != null) {
      return eval.matedSide == PlayerColor.black ? '1-0' : '0-1';
    }
    if (eval.whiteMateIn != null) {
      final m = eval.whiteMateIn!;
      return m > 0 ? '+M$m' : '-M${m.abs()}';
    }
    if (eval.whiteCp != null) {
      final pawns = eval.whiteCp! / 100.0;
      final sign = pawns > 0 ? '+' : '';
      return '$sign${pawns.toStringAsFixed(2)}';
    }
    return '—';
  }

  Color _colorFor(MoveClassification classification) =>
      switch (classification) {
        MoveClassification.brilliant => AppColors.info,
        MoveClassification.great ||
        MoveClassification.best ||
        MoveClassification.excellent => AppColors.success,
        MoveClassification.good => AppColors.textSecondary,
        MoveClassification.inaccuracy => AppColors.warning,
        MoveClassification.mistake ||
        MoveClassification.blunder ||
        MoveClassification.missedWin => AppColors.error,
        MoveClassification.forced => AppColors.textSecondary,
        MoveClassification.unknown => AppColors.textMuted,
      };
}
