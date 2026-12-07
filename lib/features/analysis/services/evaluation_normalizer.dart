import 'dart:math' as math;

import '../../../data/models/game_result.dart';
import '../models/position_evaluation.dart';

/// Qualitative prospect bucket from a player's perspective.
enum OutcomeProspect { winning, equalOrBalanced, losing, unknown }

/// Detailed perspective-aware comparison between [evalBefore] and [evalAfter] for one move.
class EvaluationComparisonResult {
  const EvaluationComparisonResult({
    required this.mover,
    required this.beforeWhiteAnchoredCp,
    required this.afterWhiteAnchoredCp,
    required this.beforeMoverScoreCp,
    required this.afterMoverScoreCp,
    required this.centipawnLoss,
    required this.rawDeltaMoverCp,
    required this.whiteSwingCp,
    required this.forcedMateAvailable,
    required this.forcedMateMissed,
    required this.forcedMateAllowedToOpponent,
    required this.outcomeBefore,
    required this.outcomeAfter,
    required this.outcomeProspectChanged,
  });

  final PlayerColor mover;
  final int? beforeWhiteAnchoredCp;
  final int? afterWhiteAnchoredCp;
  final int? beforeMoverScoreCp;
  final int? afterMoverScoreCp;

  /// Non-negative centipawn loss capped at `EvaluationNormalizer.defaultMaxCpLoss`.
  final int? centipawnLoss;

  /// Signed change from [mover]'s POV (`after - before`; positive = improved, negative = worsened).
  final int? rawDeltaMoverCp;

  /// Absolute evaluation swing in White-positive anchored centipawns.
  final int whiteSwingCp;

  /// True when [mover] had a forced checkmate available before moving.
  final bool forcedMateAvailable;

  /// True when [mover] lost a forced checkmate without delivering checkmate.
  final bool forcedMateMissed;

  /// True when the move allowed a forced checkmate for the opponent where none existed prior.
  final bool forcedMateAllowedToOpponent;

  final OutcomeProspect outcomeBefore;
  final OutcomeProspect outcomeAfter;

  /// True when [outcomeBefore] and [outcomeAfter] represent meaningfully shifted prospects.
  final bool outcomeProspectChanged;
}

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

/// Dedicated perspective-aware evaluation comparison engine.
abstract final class EvaluationComparisonService {
  static EvaluationComparisonResult compare({
    required PositionEvaluation evalBefore,
    required PositionEvaluation evalAfter,
    required PlayerColor mover,
    int maxCpLoss = EvaluationNormalizer.defaultMaxCpLoss,
    int decisiveAdvantageCp = 150,
  }) {
    final beforeWhite = EvaluationNormalizer.toAnchoredScoreCp(
      evalBefore,
      PlayerColor.white,
    );
    final afterWhite = EvaluationNormalizer.toAnchoredScoreCp(
      evalAfter,
      PlayerColor.white,
    );
    final beforeMover = EvaluationNormalizer.toAnchoredScoreCp(
      evalBefore,
      mover,
    );
    final afterMover = EvaluationNormalizer.toAnchoredScoreCp(evalAfter, mover);

    final mateBefore = evalBefore.mateFor(mover);
    final deliveredCheckmate =
        evalAfter.matedSide != null && evalAfter.matedSide != mover;
    final mateAfter = evalAfter.matedSide != null
        ? (evalAfter.matedSide == mover ? -1 : 1)
        : evalAfter.mateFor(mover);

    final forcedMateAvailable = mateBefore != null && mateBefore > 0;
    final forcedMateAllowedToOpponent =
        mateAfter != null &&
        mateAfter < 0 &&
        (mateBefore == null || mateBefore >= 0);
    final forcedMateMissed =
        forcedMateAvailable &&
        !deliveredCheckmate &&
        (mateAfter == null || mateAfter < 0);

    final rawDelta = (beforeMover != null && afterMover != null)
        ? afterMover - beforeMover
        : null;
    final cpLoss = rawDelta == null
        ? null
        : (rawDelta >= 0 ? 0 : math.min(-rawDelta, maxCpLoss));
    final whiteSwingCp = (beforeWhite != null && afterWhite != null)
        ? (afterWhite - beforeWhite).abs()
        : 0;

    final outcomeBefore = _bucketOutcome(beforeMover, decisiveAdvantageCp);
    final outcomeAfter = _bucketOutcome(afterMover, decisiveAdvantageCp);
    final outcomeChanged =
        outcomeBefore != OutcomeProspect.unknown &&
        outcomeAfter != OutcomeProspect.unknown &&
        outcomeBefore != outcomeAfter;

    return EvaluationComparisonResult(
      mover: mover,
      beforeWhiteAnchoredCp: beforeWhite,
      afterWhiteAnchoredCp: afterWhite,
      beforeMoverScoreCp: beforeMover,
      afterMoverScoreCp: afterMover,
      centipawnLoss: cpLoss,
      rawDeltaMoverCp: rawDelta,
      whiteSwingCp: whiteSwingCp,
      forcedMateAvailable: forcedMateAvailable,
      forcedMateMissed: forcedMateMissed,
      forcedMateAllowedToOpponent: forcedMateAllowedToOpponent,
      outcomeBefore: outcomeBefore,
      outcomeAfter: outcomeAfter,
      outcomeProspectChanged: outcomeChanged,
    );
  }

  static OutcomeProspect _bucketOutcome(
    int? moverScoreCp,
    int decisiveAdvantageCp,
  ) {
    if (moverScoreCp == null) return OutcomeProspect.unknown;
    if (moverScoreCp >= decisiveAdvantageCp) return OutcomeProspect.winning;
    if (moverScoreCp <= -decisiveAdvantageCp) return OutcomeProspect.losing;
    return OutcomeProspect.equalOrBalanced;
  }
}
