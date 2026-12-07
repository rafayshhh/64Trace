import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_tokens.dart';
import '../../../data/models/game_result.dart';
import '../models/position_evaluation.dart';

/// White-positive evaluation indicator bar rendered beside or above the chessboard.
///
/// Uses a smooth logistic compression curve solely for visual bar fill scaling;
/// displayed labels report centipawns or forced mates directly without claiming
/// exact winning probabilities.
class EvaluationBar extends StatelessWidget {
  const EvaluationBar({
    super.key,
    required this.evaluation,
    this.flipped = false,
    this.horizontal = false,
  });

  final PositionEvaluation? evaluation;
  final bool flipped;
  final bool horizontal;

  /// Returns visual White share in `[0.0, 1.0]`.
  static double visualWhiteFill(PositionEvaluation? eval) {
    if (eval == null) return 0.5;
    if (eval.matedSide != null) {
      return eval.matedSide == PlayerColor.black ? 1.0 : 0.0;
    }
    if (eval.whiteMateIn != null) {
      return eval.whiteMateIn! > 0 ? 1.0 : 0.0;
    }
    final cp = eval.whiteCp;
    if (cp == null) return 0.5;
    final clamped = cp.clamp(-1200, 1200);
    final logistic = 1.0 / (1.0 + math.exp(-clamped / 260.0));
    return logistic.clamp(0.05, 0.95);
  }

  /// Formats [eval] clearly in White-positive pawn units or separate mate notation.
  static String formatLabel(PositionEvaluation? eval) {
    if (eval == null) return '—';
    if (eval.matedSide != null) {
      return eval.matedSide == PlayerColor.black ? '1-0' : '0-1';
    }
    if (eval.whiteMateIn != null) {
      final m = eval.whiteMateIn!;
      return m > 0 ? '+M$m' : '-M${m.abs()}';
    }
    final cp = eval.whiteCp;
    if (cp == null) return '—';
    if (cp == 0) return '0.0';
    final pawns = cp / 100.0;
    final sign = pawns > 0 ? '+' : '';
    if (pawns.abs() >= 10) {
      return '$sign${pawns.toStringAsFixed(0)}';
    }
    return '$sign${pawns.toStringAsFixed(1)}';
  }

  static String _semanticSummary(PositionEvaluation? eval) {
    if (eval == null) return 'Evaluation unavailable';
    if (eval.matedSide != null) {
      return eval.matedSide == PlayerColor.black
          ? 'Checkmate, White wins'
          : 'Checkmate, Black wins';
    }
    if (eval.whiteMateIn != null) {
      final m = eval.whiteMateIn!;
      return m > 0
          ? 'White has forced mate in $m'
          : 'Black has forced mate in ${m.abs()}';
    }
    final cp = eval.whiteCp;
    if (cp == null) return 'Evaluation unavailable';
    if (cp == 0) return 'Equal position 0.0';
    final side = cp > 0 ? 'White advantage' : 'Black advantage';
    final pawns = (cp.abs() / 100.0).toStringAsFixed(2);
    return '$side ${cp > 0 ? '+' : '-'}$pawns';
  }

  @override
  Widget build(BuildContext context) {
    final whiteShare = visualWhiteFill(evaluation);
    final label = formatLabel(evaluation);
    final whiteAdvantage = whiteShare >= 0.5;
    final isMate = evaluation?.isMate ?? false;

    const whiteBarColor = Color(0xFFE5E7EB);
    const blackBarColor = Color(0xFF1F242D);

    return Semantics(
      label: 'Evaluation bar: ${_semanticSummary(evaluation)}',
      child: horizontal
          ? _buildHorizontal(
              label: label,
              whiteShare: whiteShare,
              whiteAdvantage: whiteAdvantage,
              isMate: isMate,
              whiteBarColor: whiteBarColor,
              blackBarColor: blackBarColor,
            )
          : _buildVertical(
              label: label,
              whiteShare: whiteShare,
              whiteAdvantage: whiteAdvantage,
              isMate: isMate,
              whiteBarColor: whiteBarColor,
              blackBarColor: blackBarColor,
            ),
    );
  }

  Widget _buildVertical({
    required String label,
    required double whiteShare,
    required bool whiteAdvantage,
    required bool isMate,
    required Color whiteBarColor,
    required Color blackBarColor,
  }) {
    final topColor = flipped ? whiteBarColor : blackBarColor;
    final bottomColor = flipped ? blackBarColor : whiteBarColor;
    final bottomFill = flipped ? (1.0 - whiteShare) : whiteShare;

    return Container(
      width: 34,
      decoration: BoxDecoration(
        color: topColor,
        borderRadius: BorderRadius.circular(AppRadii.sm),
        border: Border.all(
          color: isMate ? AppColors.warning : AppColors.borderStrong,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Align(
            alignment: Alignment.bottomCenter,
            child: AnimatedFractionallySizedBox(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              heightFactor: bottomFill,
              widthFactor: 1.0,
              child: ColoredBox(color: bottomColor),
            ),
          ),
          Align(
            alignment: whiteAdvantage
                ? (flipped ? Alignment.topCenter : Alignment.bottomCenter)
                : (flipped ? Alignment.bottomCenter : Alignment.topCenter),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.fade,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: whiteAdvantage
                      ? const Color(0xFF0F172A)
                      : AppColors.textPrimary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHorizontal({
    required String label,
    required double whiteShare,
    required bool whiteAdvantage,
    required bool isMate,
    required Color whiteBarColor,
    required Color blackBarColor,
  }) {
    return Container(
      height: 24,
      decoration: BoxDecoration(
        color: blackBarColor,
        borderRadius: BorderRadius.circular(AppRadii.sm),
        border: Border.all(
          color: isMate ? AppColors.warning : AppColors.borderStrong,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: AnimatedFractionallySizedBox(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              widthFactor: whiteShare,
              heightFactor: 1.0,
              child: ColoredBox(color: whiteBarColor),
            ),
          ),
          Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                color: AppColors.bgPrimary.withValues(alpha: 0.72),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: isMate ? AppColors.warning : AppColors.textPrimary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
