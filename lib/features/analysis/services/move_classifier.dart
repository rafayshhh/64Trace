import '../../../data/models/game_result.dart';
import '../models/move_classification.dart';
import '../models/position_evaluation.dart';
import 'evaluation_normalizer.dart';

/// Pure move quality classifier decoupled from any specific chess engine.
class MoveClassifier {
  const MoveClassifier({this.thresholds = const ClassificationThresholds()});

  final ClassificationThresholds thresholds;

  MoveClassification classify({
    required PlayerColor mover,
    required String playedMoveUci,
    required PositionEvaluation evalBefore,
    required PositionEvaluation evalAfter,
    bool isMaterialSacrifice = false,
    bool isForcedMove = false,
  }) {
    final comparison = EvaluationComparisonService.compare(
      evalBefore: evalBefore,
      evalAfter: evalAfter,
      mover: mover,
      decisiveAdvantageCp: thresholds.decisiveAdvantageCp,
    );

    final beforeScore = comparison.beforeMoverScoreCp;
    final afterScore = comparison.afterMoverScoreCp;
    if (beforeScore == null || afterScore == null) {
      return MoveClassification.unknown;
    }

    // 1. Forced move: only one legal move existed; never mark brilliant or blunder.
    if (isForcedMove) {
      return MoveClassification.forced;
    }

    // 2. Blundered into forced mate when not already getting mated.
    if (comparison.forcedMateAllowedToOpponent) {
      return MoveClassification.blunder;
    }

    // 3. Dropped a forced mate into non-winning / losing territory.
    if (comparison.forcedMateMissed) {
      if (afterScore < -thresholds.decisiveAdvantageCp) {
        return MoveClassification.blunder;
      }
      if (afterScore < 200) return MoveClassification.missedWin;
    }

    final rawLoss = beforeScore - afterScore;
    final cpLoss = rawLoss <= 0 ? 0 : rawLoss;

    // 4. Missed Win: decisive advantage dropped sharply without losing outright.
    if (beforeScore >= thresholds.missedWinMinAdvantageCp &&
        rawLoss >= thresholds.missedWinMinLossCp &&
        afterScore < thresholds.decisiveAdvantageCp) {
      if (afterScore < -thresholds.decisiveAdvantageCp) {
        return MoveClassification.blunder;
      }
      return MoveClassification.missedWin;
    }

    final gapToSecond = _multiPvGapCp(evalBefore, mover);

    // 5. Brilliant: non-trivial sacrifice preserving top evaluation in non-won positions
    //    (never awarded from forced moves or evaluation swings alone).
    if (isMaterialSacrifice &&
        cpLoss <= thresholds.brilliantMaxCpLoss &&
        beforeScore <= thresholds.brilliantMaxAlreadyWinningCp &&
        afterScore >= 0 &&
        (evalBefore.bestMoveUci == playedMoveUci ||
            (gapToSecond != null &&
                gapToSecond >= thresholds.brilliantMinGapToSecondCp))) {
      return MoveClassification.brilliant;
    }

    // 6. Great: near-best move that swings/saves the position or stands clearly above #2.
    if (cpLoss <= thresholds.greatMaxCpLoss &&
        ((gapToSecond != null &&
                gapToSecond >= thresholds.greatMinGapToSecondCp) ||
            (beforeScore < -100 && afterScore >= 0))) {
      return MoveClassification.great;
    }

    // 7. Best move.
    if (evalBefore.bestMoveUci == playedMoveUci || cpLoss == 0) {
      return MoveClassification.best;
    }

    // 8. Near-equal position uncertainty guard: avoid noise-induced inaccuracies
    //    when both positions sit tightly inside the near-equal balance window.
    if (beforeScore.abs() <= thresholds.nearEqualBandCp &&
        afterScore.abs() <= thresholds.nearEqualBandCp &&
        cpLoss <= thresholds.excellentMaxCpLoss) {
      return MoveClassification.excellent;
    }

    // 9. Centipawn-loss tiers.
    if (cpLoss <= thresholds.excellentMaxCpLoss) {
      return MoveClassification.excellent;
    }
    if (cpLoss <= thresholds.goodMaxCpLoss) {
      return MoveClassification.good;
    }
    if (cpLoss <= thresholds.inaccuracyMaxCpLoss) {
      return MoveClassification.inaccuracy;
    }
    if (cpLoss <= thresholds.mistakeMaxCpLoss) {
      return MoveClassification.mistake;
    }
    return MoveClassification.blunder;
  }

  int? _multiPvGapCp(PositionEvaluation evalBefore, PlayerColor mover) {
    if (evalBefore.multiPvLines.length < 2) return null;
    final first = evalBefore.multiPvLines[0];
    final second = evalBefore.multiPvLines[1];
    final firstScore = EvaluationNormalizer.toAnchoredScoreCp(
      PositionEvaluation(
        whiteCp: first.whiteCp,
        whiteMateIn: first.whiteMateIn,
      ),
      mover,
    );
    final secondScore = EvaluationNormalizer.toAnchoredScoreCp(
      PositionEvaluation(
        whiteCp: second.whiteCp,
        whiteMateIn: second.whiteMateIn,
      ),
      mover,
    );
    if (firstScore == null || secondScore == null) return null;
    return firstScore - secondScore;
  }

  /// Computes piece material balance in centipawns (P=100, N/B=300, R=500, Q=900)
  /// from [perspective]'s POV using the board placement portion of [fen].
  static int materialBalanceCp(String fen, PlayerColor perspective) {
    final boardPart = fen.trim().split(' ').first;
    var whiteMaterial = 0;
    var blackMaterial = 0;
    for (final code in boardPart.codeUnits) {
      final ch = String.fromCharCode(code);
      final value = switch (ch.toLowerCase()) {
        'p' => 100,
        'n' || 'b' => 300,
        'r' => 500,
        'q' => 900,
        _ => 0,
      };
      if (value == 0) continue;
      if (ch == ch.toUpperCase()) {
        whiteMaterial += value;
      } else {
        blackMaterial += value;
      }
    }
    return perspective == PlayerColor.white
        ? whiteMaterial - blackMaterial
        : blackMaterial - whiteMaterial;
  }
}
