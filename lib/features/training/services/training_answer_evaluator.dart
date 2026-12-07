import 'dart:async';

import 'package:dartchess_webok/dartchess_webok.dart';

import '../../../data/models/game_result.dart';
import '../../analysis/models/engine_configuration.dart';
import '../../analysis/models/position_evaluation.dart';
import '../../analysis/services/chess_engine.dart';
import '../../analysis/services/evaluation_normalizer.dart';
import '../models/training_enums.dart';
import '../models/training_position.dart';
import '../models/training_records.dart';

/// Evaluates user candidate moves on [TrainingPosition] boards against saved
/// Stockfish MultiPV lines and optional live [ChessEngineService] checks.
class TrainingAnswerEvaluator {
  const TrainingAnswerEvaluator();

  static const int strictBestCpThreshold = 15;
  static const int defaultAcceptableCpTolerance = 35;

  /// Evaluates [candidateMove] played from [position.fen].
  ///
  /// Throws [ArgumentError] if [position.fen] is invalid or [candidateMove] is illegal.
  Future<TrainingFeedback> evaluateCandidateMove({
    required TrainingPosition position,
    required NormalMove candidateMove,
    int acceptableCpTolerance = defaultAcceptableCpTolerance,
    ChessEngineService? liveEngine,
  }) async {
    final pos = Position.setupPosition(
      Rule.chess,
      Setup.parseFen(position.fen),
    );
    if (!pos.isLegal(candidateMove)) {
      throw ArgumentError.value(
        candidateMove.uci,
        'candidateMove',
        'Candidate move is illegal in position FEN.',
      );
    }

    final (afterPos, attemptedSan) = pos.makeSan(candidateMove);
    final attemptedUci = candidateMove.uci.toLowerCase();
    final bestUci = position.bestMoveUci.toLowerCase();
    final expectedBestSan = _resolveBestSan(pos, position);
    final recommendedLineSan = _formatPvSan(
      pos,
      position.principalVariation.isNotEmpty
          ? position.principalVariation
          : [position.bestMoveUci],
    );

    // 1. Exact match with engine top recommendation.
    if (attemptedUci == bestUci) {
      return TrainingFeedback(
        outcome: TrainingOutcome.correct,
        attemptedMoveSan: attemptedSan,
        attemptedMoveUci: candidateMove.uci,
        expectedBestSan: expectedBestSan,
        expectedBestUci: position.bestMoveUci,
        userOriginalMoveSan: position.playedMoveSan,
        recommendedLineSan: recommendedLineSan,
        deltaCp: 0,
        message:
            'Strong find! $attemptedSan matches the engine recommendation over ${position.playedMoveSan} played in the game.',
      );
    }

    // 2. Match against cached MultiPV lines (evalBefore.multiPvLines or alternatives).
    final pvMatch = _findMatchingPvLine(position, attemptedUci);
    if (pvMatch != null) {
      final bestLine = _bestPvScoreEval(position);
      final candidateEval = PositionEvaluation(
        whiteCp: pvMatch.whiteMateIn != null ? null : pvMatch.whiteCp,
        whiteMateIn: pvMatch.whiteMateIn,
        bestMoveUci: pvMatch.primaryMoveUci,
        depth: pvMatch.depth,
      );
      final cmp = EvaluationComparisonService.compare(
        evalBefore: bestLine,
        evalAfter: candidateEval,
        mover: position.playerColor,
      );
      final loss = cmp.centipawnLoss ?? 0;

      if (!cmp.forcedMateMissed && loss <= strictBestCpThreshold) {
        return TrainingFeedback(
          outcome: TrainingOutcome.correct,
          attemptedMoveSan: attemptedSan,
          attemptedMoveUci: candidateMove.uci,
          expectedBestSan: expectedBestSan,
          expectedBestUci: position.bestMoveUci,
          userOriginalMoveSan: position.playedMoveSan,
          recommendedLineSan: recommendedLineSan,
          deltaCp: loss,
          message:
              'Excellent! $attemptedSan is virtually equal to the top line $expectedBestSan (diff ${loss}cp).',
        );
      }

      if (!cmp.forcedMateMissed &&
          !cmp.forcedMateAllowedToOpponent &&
          loss <= acceptableCpTolerance) {
        return TrainingFeedback(
          outcome: TrainingOutcome.acceptableAlternative,
          attemptedMoveSan: attemptedSan,
          attemptedMoveUci: candidateMove.uci,
          expectedBestSan: expectedBestSan,
          expectedBestUci: position.bestMoveUci,
          userOriginalMoveSan: position.playedMoveSan,
          recommendedLineSan: recommendedLineSan,
          deltaCp: loss,
          message:
              '$attemptedSan is a playable alternative (${_formatPawnLoss(loss)} behind $expectedBestSan) and avoids the game error ${position.playedMoveSan}.',
        );
      }

      return TrainingFeedback(
        outcome: TrainingOutcome.incorrect,
        attemptedMoveSan: attemptedSan,
        attemptedMoveUci: candidateMove.uci,
        expectedBestSan: expectedBestSan,
        expectedBestUci: position.bestMoveUci,
        userOriginalMoveSan: position.playedMoveSan,
        recommendedLineSan: recommendedLineSan,
        deltaCp: loss,
        message: cmp.forcedMateMissed
            ? '$attemptedSan misses a forced mate. Look closely at $expectedBestSan.'
            : '$attemptedSan loses ${_formatPawnLoss(loss)} compared with $expectedBestSan. Compare your line with the engine continuation.',
      );
    }

    // 3. User replayed the exact mistake/blunder from the original game.
    if (attemptedUci == position.playedMoveUci.toLowerCase()) {
      final gameLoss = position.centipawnLoss;
      final isPlayable =
          !position.forcedMateMissed &&
          gameLoss != null &&
          gameLoss <= acceptableCpTolerance;
      return TrainingFeedback(
        outcome: isPlayable
            ? TrainingOutcome.acceptableAlternative
            : TrainingOutcome.incorrect,
        attemptedMoveSan: attemptedSan,
        attemptedMoveUci: candidateMove.uci,
        expectedBestSan: expectedBestSan,
        expectedBestUci: position.bestMoveUci,
        userOriginalMoveSan: position.playedMoveSan,
        recommendedLineSan: recommendedLineSan,
        deltaCp: gameLoss,
        message: isPlayable
            ? '$attemptedSan matches the game move, which was within tolerance compared with $expectedBestSan.'
            : '$attemptedSan was the move played in the game (${position.classification.displayName}'
                  '${gameLoss != null ? ', ${_formatPawnLoss(gameLoss)} loss' : ''}). Try finding why $expectedBestSan works better.',
      );
    }

    // 4. Optional live engine verification for uncached legal candidate moves.
    if (liveEngine != null) {
      final liveFeedback = await _evaluateWithLiveEngine(
        position: position,
        posAfter: afterPos,
        candidateMove: candidateMove,
        attemptedSan: attemptedSan,
        expectedBestSan: expectedBestSan,
        recommendedLineSan: recommendedLineSan,
        acceptableCpTolerance: acceptableCpTolerance,
        liveEngine: liveEngine,
      );
      if (liveFeedback != null) {
        return liveFeedback;
      }
    }

    // 5. Honest fallback when uncached move cannot be live-verified.
    return TrainingFeedback(
      outcome: TrainingOutcome.incorrect,
      attemptedMoveSan: attemptedSan,
      attemptedMoveUci: candidateMove.uci,
      expectedBestSan: expectedBestSan,
      expectedBestUci: position.bestMoveUci,
      userOriginalMoveSan: position.playedMoveSan,
      recommendedLineSan: recommendedLineSan,
      message:
          '$attemptedSan differs from the engine line $expectedBestSan (uncached move without live engine check).',
    );
  }

  /// Builds neutral reveal feedback when the user asks to view the solution.
  TrainingFeedback buildRevealFeedback(TrainingPosition position) {
    final pos = Position.setupPosition(
      Rule.chess,
      Setup.parseFen(position.fen),
    );
    final expectedBestSan = _resolveBestSan(pos, position);
    final recommendedLineSan = _formatPvSan(
      pos,
      position.principalVariation.isNotEmpty
          ? position.principalVariation
          : [position.bestMoveUci],
    );

    return TrainingFeedback(
      outcome: TrainingOutcome.incorrect,
      attemptedMoveSan: 'Revealed',
      attemptedMoveUci: '',
      expectedBestSan: expectedBestSan,
      expectedBestUci: position.bestMoveUci,
      userOriginalMoveSan: position.playedMoveSan,
      recommendedLineSan: recommendedLineSan,
      deltaCp: position.centipawnLoss,
      message:
          'Engine best move: $expectedBestSan (instead of ${position.playedMoveSan} played in the game).',
    );
  }

  Future<TrainingFeedback?> _evaluateWithLiveEngine({
    required TrainingPosition position,
    required Position posAfter,
    required NormalMove candidateMove,
    required String attemptedSan,
    required String expectedBestSan,
    required List<String> recommendedLineSan,
    required int acceptableCpTolerance,
    required ChessEngineService liveEngine,
  }) async {
    try {
      if (!await liveEngine.isAvailable()) return null;
      if (liveEngine.status == EngineStatus.uninitialized ||
          liveEngine.status == EngineStatus.error) {
        await liveEngine.initialize();
      }
      if (liveEngine.status != EngineStatus.ready) return null;

      final PositionEvaluation evalAfter;
      if (posAfter.isCheckmate) {
        evalAfter = PositionEvaluation(
          isTerminal: true,
          matedSide: posAfter.turn == Side.white
              ? PlayerColor.white
              : PlayerColor.black,
        );
      } else if (posAfter.isGameOver) {
        evalAfter = const PositionEvaluation(whiteCp: 0, isTerminal: true);
      } else {
        final searchConfig = EngineConfiguration(
          depth: position.configuration.depth.clamp(8, 12),
          movetimeMs: 450,
          multiPv: 1,
        );
        final res = await liveEngine
            .evaluatePosition(posAfter.fen, searchConfig)
            .timeout(const Duration(seconds: 3));
        evalAfter = res.toPositionEvaluation();
      }

      final cmp = EvaluationComparisonService.compare(
        evalBefore: _bestPvScoreEval(position),
        evalAfter: evalAfter,
        mover: position.playerColor,
      );
      final loss = cmp.centipawnLoss ?? 0;

      if (!cmp.forcedMateMissed && loss <= strictBestCpThreshold) {
        return TrainingFeedback(
          outcome: TrainingOutcome.correct,
          attemptedMoveSan: attemptedSan,
          attemptedMoveUci: candidateMove.uci,
          expectedBestSan: expectedBestSan,
          expectedBestUci: position.bestMoveUci,
          userOriginalMoveSan: position.playedMoveSan,
          recommendedLineSan: recommendedLineSan,
          deltaCp: loss,
          evaluatedByLiveEngine: true,
          message:
              'Strong find! Live engine confirms $attemptedSan maintains the position as well as $expectedBestSan.',
        );
      }
      if (!cmp.forcedMateMissed &&
          !cmp.forcedMateAllowedToOpponent &&
          loss <= acceptableCpTolerance) {
        return TrainingFeedback(
          outcome: TrainingOutcome.acceptableAlternative,
          attemptedMoveSan: attemptedSan,
          attemptedMoveUci: candidateMove.uci,
          expectedBestSan: expectedBestSan,
          expectedBestUci: position.bestMoveUci,
          userOriginalMoveSan: position.playedMoveSan,
          recommendedLineSan: recommendedLineSan,
          deltaCp: loss,
          evaluatedByLiveEngine: true,
          message:
              '$attemptedSan is a playable alternative (${_formatPawnLoss(loss)} from $expectedBestSan).',
        );
      }

      return TrainingFeedback(
        outcome: TrainingOutcome.incorrect,
        attemptedMoveSan: attemptedSan,
        attemptedMoveUci: candidateMove.uci,
        expectedBestSan: expectedBestSan,
        expectedBestUci: position.bestMoveUci,
        userOriginalMoveSan: position.playedMoveSan,
        recommendedLineSan: recommendedLineSan,
        deltaCp: loss,
        evaluatedByLiveEngine: true,
        message: cmp.forcedMateMissed
            ? '$attemptedSan misses a forced checkmate. Look for $expectedBestSan.'
            : '$attemptedSan concedes ${_formatPawnLoss(loss)} relative to $expectedBestSan.',
      );
    } catch (_) {
      return null;
    }
  }

  static PvLine? _findMatchingPvLine(
    TrainingPosition position,
    String candidateUci,
  ) {
    for (final line in position.evalBefore.multiPvLines) {
      if (line.primaryMoveUci?.toLowerCase() == candidateUci) {
        return line;
      }
    }
    for (final line in position.alternatives) {
      if (line.primaryMoveUci?.toLowerCase() == candidateUci) {
        return line;
      }
    }
    return null;
  }

  static PositionEvaluation _bestPvScoreEval(TrainingPosition position) {
    if (position.evalBefore.multiPvLines.isNotEmpty) {
      final top = position.evalBefore.multiPvLines.first;
      return PositionEvaluation(
        whiteCp: top.whiteMateIn != null ? null : top.whiteCp,
        whiteMateIn: top.whiteMateIn,
        bestMoveUci: position.bestMoveUci,
        depth: top.depth,
      );
    }
    return position.evalBefore;
  }

  static String _resolveBestSan(Position pos, TrainingPosition position) {
    final existing = position.bestMoveSan?.trim();
    if (existing != null && existing.isNotEmpty) return existing;
    final bestMove = Move.fromUci(position.bestMoveUci);
    if (bestMove != null && pos.isLegal(bestMove)) {
      final (_, san) = pos.makeSan(bestMove);
      return san;
    }
    return position.bestMoveUci;
  }

  static List<String> _formatPvSan(Position startPos, List<String> pvUci) {
    final sans = <String>[];
    var current = startPos;
    for (final raw in pvUci.take(6)) {
      final m = Move.fromUci(raw);
      if (m == null || !current.isLegal(m)) break;
      final (next, san) = current.makeSan(m);
      sans.add(san);
      current = next;
    }
    return sans;
  }

  static String _formatPawnLoss(int cp) {
    final pawns = (cp / 100.0).toStringAsFixed(2);
    return '$pawns ($cp cp)';
  }
}
