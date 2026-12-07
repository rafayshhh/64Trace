import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_tokens.dart';
import '../../../data/models/game_result.dart';
import '../models/game_analysis.dart';
import '../models/move_analysis.dart';
import '../models/move_classification.dart';
import '../models/position_evaluation.dart';
import 'evaluation_bar.dart';
import 'move_classification_badge.dart';

/// Interactive White-positive evaluation graph plotted across game plies.
///
/// Marks forced mate sequences distinctly, highlights blunders/mistakes/inaccuracies/
/// missed wins/critical swings, and synchronizes tap/click selection with the board.
class EvaluationGraph extends StatelessWidget {
  const EvaluationGraph({
    super.key,
    required this.analysis,
    required this.selectedPositionIndex,
    required this.onSelectPosition,
    this.height = 156,
  });

  final GameAnalysis? analysis;
  final int selectedPositionIndex;
  final ValueChanged<int> onSelectPosition;
  final double height;

  static double toChartPawns(PositionEvaluation eval) {
    if (eval.matedSide != null) {
      return eval.matedSide == PlayerColor.black ? 10.0 : -10.0;
    }
    if (eval.whiteMateIn != null) {
      return eval.whiteMateIn! > 0 ? 10.0 : -10.0;
    }
    final cp = eval.whiteCp ?? 0;
    return (cp / 100.0).clamp(-9.5, 9.5).toDouble();
  }

  @override
  Widget build(BuildContext context) {
    final moves = analysis?.moves ?? const <MoveAnalysis>[];
    final theme = Theme.of(context);

    if (moves.isEmpty) {
      return SizedBox(
        height: height,
        child: Center(
          child: Text(
            'Run local Stockfish analysis to generate the evaluation graph.',
            style: theme.textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    final spots = <FlSpot>[
      FlSpot(0, toChartPawns(moves.first.evalBefore)),
      for (final m in moves)
        FlSpot(m.ply.toDouble(), toChartPawns(m.evalAfter)),
    ];

    final maxX = moves.length.toDouble();
    final clampedSelected = selectedPositionIndex.clamp(0, moves.length);

    return RepaintBoundary(
      child: Semantics(
        label: 'Evaluation graph across ${moves.length} half-moves',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: AppSpacing.md,
              runSpacing: AppSpacing.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.spaceBetween,
              children: [
                Text('Evaluation Graph', style: theme.textTheme.titleSmall),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  children: const [
                    _LegendDot(color: AppColors.error, label: 'Blunder / Miss'),
                    _LegendDot(
                      color: AppColors.warning,
                      label: 'Mistake / Mate',
                    ),
                    _LegendDot(
                      color: AppColors.info,
                      label: 'Great / Brilliant',
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            SizedBox(
              height: height,
              child: LineChart(
                LineChartData(
                  minX: 0,
                  maxX: maxX > 0 ? maxX : 1,
                  minY: -10.0,
                  maxY: 10.0,
                  clipData: const FlClipData.all(),
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    horizontalInterval: 5.0,
                    getDrawingHorizontalLine: (value) => FlLine(
                      color: AppColors.borderSubtle.withValues(alpha: 0.65),
                      strokeWidth: 1,
                    ),
                  ),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 20,
                        interval: (moves.length / 4)
                            .ceil()
                            .clamp(1, 20)
                            .toDouble(),
                        getTitlesWidget: (value, meta) {
                          final ply = value.round();
                          if (ply == 0) {
                            return const Text(
                              '0',
                              style: TextStyle(
                                fontSize: 10,
                                color: AppColors.textMuted,
                              ),
                            );
                          }
                          final moveNum = (ply + 1) ~/ 2;
                          return Text(
                            '$moveNum',
                            style: const TextStyle(
                              fontSize: 10,
                              color: AppColors.textMuted,
                            ),
                          );
                        },
                      ),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 32,
                        interval: 5.0,
                        getTitlesWidget: (value, meta) {
                          if (value == 10.0) {
                            return const Text(
                              '+M',
                              style: TextStyle(
                                fontSize: 10,
                                color: AppColors.textMuted,
                              ),
                            );
                          }
                          if (value == -10.0) {
                            return const Text(
                              '-M',
                              style: TextStyle(
                                fontSize: 10,
                                color: AppColors.textMuted,
                              ),
                            );
                          }
                          final label = value == 0
                              ? '0'
                              : (value > 0
                                    ? '+${value.toInt()}'
                                    : '${value.toInt()}');
                          return Text(
                            label,
                            style: const TextStyle(
                              fontSize: 10,
                              color: AppColors.textMuted,
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  borderData: FlBorderData(
                    show: true,
                    border: Border.all(color: AppColors.borderSubtle),
                  ),
                  extraLinesData: ExtraLinesData(
                    horizontalLines: [
                      HorizontalLine(
                        y: 0,
                        color: AppColors.borderStrong,
                        strokeWidth: 1.2,
                      ),
                    ],
                    verticalLines: [
                      VerticalLine(
                        x: clampedSelected.toDouble(),
                        color: AppColors.accent.withValues(alpha: 0.85),
                        strokeWidth: 1.5,
                        dashArray: [4, 4],
                      ),
                    ],
                  ),
                  lineTouchData: LineTouchData(
                    enabled: true,
                    handleBuiltInTouches: true,
                    touchSpotThreshold: 28,
                    touchCallback: (event, response) {
                      if (event is FlTapUpEvent &&
                          response != null &&
                          response.lineBarSpots != null &&
                          response.lineBarSpots!.isNotEmpty) {
                        final idx = response.lineBarSpots!.first.x
                            .round()
                            .clamp(0, moves.length);
                        onSelectPosition(idx);
                      }
                    },
                    touchTooltipData: LineTouchTooltipData(
                      getTooltipColor: (_) => AppColors.bgElevated,
                      getTooltipItems: (touchedSpots) {
                        return touchedSpots.map((spot) {
                          final ply = spot.x.round().clamp(0, moves.length);
                          if (ply == 0) {
                            final startEval = EvaluationBar.formatLabel(
                              moves.first.evalBefore,
                            );
                            return LineTooltipItem(
                              'Start: $startEval',
                              const TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            );
                          }
                          final move = moves[ply - 1];
                          final prefix = move.side == PlayerColor.white
                              ? '${move.moveNumber}.'
                              : '${move.moveNumber}...';
                          final evalLabel = EvaluationBar.formatLabel(
                            move.evalAfter,
                          );
                          final badge = MoveClassificationBadge.styleFor(
                            move.classification,
                          );
                          return LineTooltipItem(
                            '$prefix ${move.playedMoveSan} ($evalLabel)\n${badge.label}',
                            TextStyle(
                              color: badge.color,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          );
                        }).toList();
                      },
                    ),
                  ),
                  lineBarsData: [
                    LineChartBarData(
                      spots: spots,
                      isCurved: false,
                      color: AppColors.textPrimary.withValues(alpha: 0.82),
                      barWidth: 2,
                      aboveBarData: BarAreaData(
                        show: true,
                        color: const Color(0xFFE5E7EB).withValues(alpha: 0.14),
                        cutOffY: 0,
                        applyCutOffY: true,
                      ),
                      belowBarData: BarAreaData(
                        show: true,
                        color: AppColors.bgElevated.withValues(alpha: 0.55),
                        cutOffY: 0,
                        applyCutOffY: true,
                      ),
                      dotData: FlDotData(
                        show: true,
                        getDotPainter: (spot, percent, barData, index) {
                          final ply = spot.x.round();
                          final isSelected = ply == clampedSelected;
                          final move = ply > 0 && ply <= moves.length
                              ? moves[ply - 1]
                              : null;
                          final isMate = move?.evalAfter.isMate ?? false;
                          final cls = move?.classification;
                          final notable =
                              cls == MoveClassification.blunder ||
                              cls == MoveClassification.missedWin ||
                              cls == MoveClassification.mistake ||
                              cls == MoveClassification.inaccuracy ||
                              cls == MoveClassification.brilliant ||
                              cls == MoveClassification.great;

                          if (!isSelected && !notable && !isMate) {
                            return FlDotCirclePainter(
                              radius: 0,
                              color: Colors.transparent,
                            );
                          }

                          final color = cls != null && notable
                              ? MoveClassificationBadge.styleFor(cls).color
                              : (isMate ? AppColors.warning : AppColors.accent);

                          return FlDotCirclePainter(
                            radius: isSelected ? 5.2 : 3.6,
                            color: color,
                            strokeWidth: isSelected ? 2.0 : 1.0,
                            strokeColor: isSelected
                                ? Colors.white
                                : (isMate ? AppColors.warning : color),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(fontSize: 10, color: AppColors.textMuted),
        ),
      ],
    );
  }
}
