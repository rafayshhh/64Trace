import 'dart:math' as math;

import '../../../data/models/game_result.dart';
import '../models/position_evaluation.dart';

/// Pure evaluation perspective normalization and centipawn-loss calculation.
///
/// Mate scores are anchored at +/- [mateAnchorCp] (10,000 cp) minus distance
/// penalty so closer mates always rank strictly higher. For aggregate ACPL
/// stability, per-move centipawn loss is capped at [defaultMaxCpLoss] (1,000 cp).
abstract final class EvaluationNormalizer {
  static const int mateAnchorCp = 10000;
  static const int defaultMaxCpLoss = 1000;

  /// Converts [eval] into a scalar integer score from [perspective]'s POV.
  /// Returns null if [eval] has neither centipawn nor mate information.
  static int? toAnchoredScoreCp(
    PositionEvaluation eval,
    PlayerColor perspective,
  ) {
    if (eval.matedSide != null) {
      return eval.matedSide == perspective ? -mateAnchorCp : mateAnchorCp;
    }

    final mate = eval.mateFor(perspective);
    if (mate != null) {
      if (mate > 0) {
        return mateAnchorCp - math.min(mate, 99) * 10;
      }
      if (mate < 0) {
        return -mateAnchorCp + math.min(-mate, 99) * 10;
      }
      return 0;
    }

    final cp = eval.centipawnsFor(perspective);
    if (cp == null) return null;
    return cp.clamp(-9000, 9000);
  }

  /// Computes non-negative centipawn loss for [mover] moving from [evalBefore]
  /// to [evalAfter], capped at [maxCpLoss].
  static int? computeCentipawnLoss({
    required PositionEvaluation evalBefore,
    required PositionEvaluation evalAfter,
    required PlayerColor mover,
    int maxCpLoss = defaultMaxCpLoss,
  }) {
    final before = toAnchoredScoreCp(evalBefore, mover);
    final after = toAnchoredScoreCp(evalAfter, mover);
    if (before == null || after == null) return null;

    final rawLoss = before - after;
    if (rawLoss <= 0) return 0;
    return math.min(rawLoss, maxCpLoss);
  }
}
