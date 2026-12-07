import '../../../data/models/game_result.dart';
import '../models/game_insights.dart';
import '../models/move_analysis.dart';
import '../models/move_classification.dart';
import 'evaluation_normalizer.dart';

/// Aggregates game-level classification counts, evaluation swings,
/// critical moments, and turning points from per-move analyses.
abstract final class GameInsightsService {
  static GameInsights buildInsights({
    required List<MoveAnalysis> moves,
    int maxCriticalMoments = 10,
    int turningPointMinSwingCp = 150,
  }) {
    var brilliant = 0;
    var great = 0;
    var best = 0;
    var excellent = 0;
    var good = 0;
    var inaccuracies = 0;
    var mistakes = 0;
    var blunders = 0;
    var missedWins = 0;
    var forced = 0;

    var biggestSwing = 0;
    int? biggestSwingMoveNumber;
    PlayerColor? biggestSwingPlayer;

    final criticalCandidates = <CriticalMoment>[];

    for (final move in moves) {
      switch (move.classification) {
        case MoveClassification.brilliant:
          brilliant++;
        case MoveClassification.great:
          great++;
        case MoveClassification.best:
          best++;
        case MoveClassification.excellent:
          excellent++;
        case MoveClassification.good:
          good++;
        case MoveClassification.inaccuracy:
          inaccuracies++;
        case MoveClassification.mistake:
          mistakes++;
        case MoveClassification.blunder:
          blunders++;
        case MoveClassification.missedWin:
          missedWins++;
        case MoveClassification.forced:
          forced++;
        case MoveClassification.unknown:
          break;
      }

      final comparison = EvaluationComparisonService.compare(
        evalBefore: move.evalBefore,
        evalAfter: move.evalAfter,
        mover: move.side,
      );

      final swing = comparison.whiteSwingCp;
      if (swing > biggestSwing) {
        biggestSwing = swing;
        biggestSwingMoveNumber = move.moveNumber;
        biggestSwingPlayer = move.side;
      }

      final isTurningPoint =
          move.outcomeProspectChanged || swing >= turningPointMinSwingCp;
      final isCritical =
          move.classification == MoveClassification.blunder ||
          move.classification == MoveClassification.missedWin ||
          move.classification == MoveClassification.mistake ||
          move.classification == MoveClassification.brilliant ||
          move.classification == MoveClassification.great ||
          move.forcedMateMissed ||
          isTurningPoint;

      if (isCritical) {
        criticalCandidates.add(
          CriticalMoment(
            ply: move.ply,
            moveNumber: move.moveNumber,
            playerColor: move.side,
            movePlayed: move.playedMoveSan,
            evalBefore: move.evalBefore,
            evalAfter: move.evalAfter,
            classification: move.classification,
            swingCp: swing,
            shortExplanation:
                move.explanation ?? move.classification.displayName,
            positionFen: move.fenBefore,
            fenAfter: move.fenAfter,
            isTurningPoint: isTurningPoint,
          ),
        );
      }
    }

    // Rank critical moments by swing magnitude (then ply) while capping list length cleanly,
    // then return in chronological ply order for readable inspection.
    final ranked = List<CriticalMoment>.of(criticalCandidates)
      ..sort((a, b) {
        final cmp = b.swingCp.compareTo(a.swingCp);
        return cmp != 0 ? cmp : a.ply.compareTo(b.ply);
      });
    final selected = ranked.take(maxCriticalMoments).toList()
      ..sort((a, b) => a.ply.compareTo(b.ply));

    final turningPoints = selected.where((m) => m.isTurningPoint).toList();

    return GameInsights(
      totalMovesAnalyzed: moves.length,
      brilliantMoves: brilliant,
      greatMoves: great,
      bestMoves: best,
      excellentMoves: excellent,
      goodMoves: good,
      inaccuracies: inaccuracies,
      mistakes: mistakes,
      blunders: blunders,
      missedWins: missedWins,
      forcedMoves: forced,
      biggestEvaluationSwingCp: biggestSwing,
      biggestSwingMoveNumber: biggestSwingMoveNumber,
      biggestSwingPlayer: biggestSwingPlayer,
      criticalMoments: List<CriticalMoment>.unmodifiable(selected),
      majorTurningPoints: List<CriticalMoment>.unmodifiable(turningPoints),
    );
  }
}
