import 'dart:math' as math;

import '../../../data/models/game_result.dart';
import '../models/game_analysis.dart';
import '../models/move_analysis.dart';
import '../models/move_classification.dart';
import '../models/position_evaluation.dart';
import 'evaluation_normalizer.dart';

/// Independent White and Black proprietary accuracy estimates for an analyzed game.
class SideAccuracySummary {
  const SideAccuracySummary({
    required this.whiteAccuracy,
    required this.blackAccuracy,
    this.disclaimer = AccuracyCalculator.methodologyDisclaimer,
  });

  final double? whiteAccuracy;
  final double? blackAccuracy;
  final String disclaimer;
}

/// Computes local, proprietary win-probability-based game accuracy estimates.
///
/// Formula:
/// 1. Map each position's mover-perspective score `s` to expected win probability:
///    - Forced mate for mover -> `1.0`, forced mate against mover -> `0.0`
///    - Centipawns `s` clamped to `[-1500, 1500]`: `W(s) = 1 / (1 + 10^(-s / 400))`
/// 2. Win-probability loss for a move: `dW = max(0, W(before) - W(after))`
/// 3. Per-move accuracy: `clamp(103.1668 * exp(-3.5 * dW) - 3.1668, 0.0, 100.0)`
/// 4. Side accuracy is the arithmetic mean across all evaluable moves for that side.
abstract final class AccuracyCalculator {
  static const String methodologyDisclaimer =
      GameAnalysis.defaultAccuracyDisclaimer;

  /// Converts [eval] from [perspective]'s POV into expected win probability in `[0.0, 1.0]`.
  static double? winProbabilityFor(
    PositionEvaluation eval,
    PlayerColor perspective,
  ) {
    if (eval.matedSide != null) {
      return eval.matedSide == perspective ? 0.0 : 1.0;
    }

    final mate = eval.mateFor(perspective);
    if (mate != null) {
      if (mate > 0) return 1.0;
      if (mate < 0) return 0.0;
      return 0.5;
    }

    final cp = eval.centipawnsFor(perspective);
    if (cp == null) return null;
    final clamped = cp.clamp(-1500, 1500);
    return 1.0 / (1.0 + math.pow(10.0, -clamped / 400.0));
  }

  /// Calculates proprietary accuracy in `[0.0, 100.0]` for a single move.
  /// Returns null when before/after evaluation evidence is missing.
  static double? moveAccuracy({
    required PositionEvaluation evalBefore,
    required PositionEvaluation evalAfter,
    required PlayerColor mover,
    MoveClassification? classification,
  }) {
    if (classification == MoveClassification.forced) {
      return 100.0;
    }
    final wBefore = winProbabilityFor(evalBefore, mover);
    final wAfter = winProbabilityFor(evalAfter, mover);
    if (wBefore == null || wAfter == null) return null;

    final deltaWinProb = math.max(0.0, wBefore - wAfter);
    if (deltaWinProb == 0.0) return 100.0;

    final raw = 103.1668 * math.exp(-3.5 * deltaWinProb) - 3.1668;
    return raw.clamp(0.0, 100.0);
  }

  /// Computes White and Black game accuracy independently across [moves].
  static SideAccuracySummary calculate({required List<MoveAnalysis> moves}) {
    var whiteSum = 0.0;
    var whiteCount = 0;
    var blackSum = 0.0;
    var blackCount = 0;

    for (final move in moves) {
      final score = moveAccuracy(
        evalBefore: move.evalBefore,
        evalAfter: move.evalAfter,
        mover: move.side,
        classification: move.classification,
      );
      if (score == null) continue;
      if (move.side == PlayerColor.white) {
        whiteSum += score;
        whiteCount++;
      } else {
        blackSum += score;
        blackCount++;
      }
    }

    return SideAccuracySummary(
      whiteAccuracy: whiteCount > 0 ? whiteSum / whiteCount : null,
      blackAccuracy: blackCount > 0 ? blackSum / blackCount : null,
    );
  }

  /// Exposed for unit diagnostics on raw score anchoring vs win probability.
  static int? anchoredScore(PositionEvaluation eval, PlayerColor side) =>
      EvaluationNormalizer.toAnchoredScoreCp(eval, side);
}
