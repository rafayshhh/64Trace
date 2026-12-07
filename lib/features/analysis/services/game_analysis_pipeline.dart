import 'dart:async';

import 'package:dartchess_webok/dartchess_webok.dart';

import '../../../core/errors/app_failure.dart';
import '../../../data/models/chess_game.dart';
import '../../../data/models/game_result.dart';
import '../exceptions/engine_exceptions.dart';
import '../exceptions/pgn_replay_exceptions.dart';
import '../models/analysis_progress.dart';
import '../models/engine_configuration.dart';
import '../models/engine_evaluation.dart';
import '../models/game_analysis.dart';
import '../models/game_position.dart';
import '../models/game_position_sequence.dart';
import '../models/move_analysis.dart';
import '../models/move_classification.dart';
import '../models/position_analysis_result.dart';
import '../models/position_evaluation.dart';
import 'accuracy_calculator.dart';
import 'chess_engine.dart';
import 'evaluation_normalizer.dart';
import 'game_insights_service.dart';
import 'move_classifier.dart';
import 'move_explanation_service.dart';
import 'pgn_position_reconstructor.dart';
import 'pgn_replay_service.dart';

/// Orchestrates PGN replay into legal [GamePositionSequence]s, local Stockfish
/// position evaluation, CPL normalization, and move classification.
class GameAnalysisPipeline {
  const GameAnalysisPipeline({
    this.replayService = const PgnReplayService(),
    this.reconstructor = const PgnPositionReconstructor(),
    this.classifier = const MoveClassifier(),
  });

  final PgnReplayService replayService;
  final PgnPositionReconstructor reconstructor;
  final MoveClassifier classifier;

  /// Evaluates every position in [sequence] sequentially through [engine],
  /// strictly associating results by deterministic `positionIndex` and FEN.
  Future<PositionSequenceAnalysisResult> analyzePositionSequence({
    required GamePositionSequence sequence,
    required ChessEngineService engine,
    required EngineConfiguration configuration,
    bool Function()? isCancelled,
    bool Function()? isPaused,
    Map<int, EngineEvaluation>? resumedEvaluations,
    void Function(AnalysisCheckpoint checkpoint)? onCheckpoint,
    void Function(AnalysisProgress progress)? onProgress,
  }) async {
    if (sequence.positions.isEmpty) {
      throw const MissingPgnException(
        'Game position sequence has no positions.',
      );
    }

    final totalPositions = sequence.positions.length;
    final totalPlies = sequence.totalHalfMoves;
    final entriesByIndex = <int, PositionAnalysisEntry>{};
    final checkpointEvals = <int, EngineEvaluation>{};

    if (resumedEvaluations != null) {
      for (final pos in sequence.positions) {
        final cached = resumedEvaluations[pos.positionIndex];
        if (cached != null && cached.fen == pos.fen) {
          entriesByIndex[pos.positionIndex] = PositionAnalysisEntry(
            position: pos,
            evaluation: cached,
            engineName: engine.engineName,
            engineVersion: engine.engineVersion,
            evaluatedAtUtc: cached.analyzedAtUtc,
          );
          checkpointEvals[pos.positionIndex] = cached;
        }
      }
    }

    final totalWatch = Stopwatch()..start();
    var newlyMeasuredEngineCalls = 0;
    var newlyMeasuredMs = 0;

    final hasRemainingEngineWork = sequence.positions.any(
      (p) =>
          !entriesByIndex.containsKey(p.positionIndex) &&
          !(p.isFinal && sequence.isFinalTerminal),
    );

    if (hasRemainingEngineWork) {
      if (engine.status != EngineStatus.ready) {
        onProgress?.call(
          AnalysisProgress(
            status: AnalysisStatus.initializingEngine,
            gameId: sequence.gameId,
            totalPlies: totalPlies,
            totalPositions: totalPositions,
            completedPositions: entriesByIndex.length,
          ),
        );
        await engine.initialize();
      }

      _checkControlSignals(
        isCancelled: isCancelled,
        isPaused: isPaused,
        checkpointGameId: sequence.gameId,
        configuration: configuration,
        checkpointEvals: checkpointEvals,
        onCheckpoint: onCheckpoint,
      );

      await engine.newGame();
    }

    for (final position in sequence.positions) {
      if (entriesByIndex.containsKey(position.positionIndex)) {
        continue;
      }

      if (isCancelled?.call() ?? false) {
        await engine.stop();
        throw const AnalysisCancelledFailure();
      }
      if (isPaused?.call() ?? false) {
        await engine.stop();
        _emitCheckpoint(
          gameId: sequence.gameId,
          configuration: configuration,
          checkpointEvals: checkpointEvals,
          onCheckpoint: onCheckpoint,
        );
        throw const AnalysisPausedFailure();
      }

      final maxDuration = configuration.maxTotalDuration;
      if (maxDuration != null && totalWatch.elapsed >= maxDuration) {
        await engine.stop();
        throw EngineTimeoutException(
          'Analysis exceeded total duration limit of ${maxDuration.inSeconds}s.',
        );
      }

      if (position.isFinal && sequence.isFinalTerminal) {
        final terminalEval = EngineEvaluation(
          fen: position.fen,
          centipawnScore: sequence.isFinalCheckmate ? null : 0,
          sideToMove: position.sideToMove,
          depth: 0,
          analyzedAtUtc: DateTime.now().toUtc(),
          isTerminal: true,
          matedSide: sequence.isFinalCheckmate ? position.sideToMove : null,
        );
        entriesByIndex[position.positionIndex] = PositionAnalysisEntry(
          position: position,
          evaluation: terminalEval,
          engineName: engine.engineName,
          engineVersion: engine.engineVersion,
          evaluatedAtUtc: terminalEval.analyzedAtUtc,
        );
        checkpointEvals[position.positionIndex] = terminalEval;
        onProgress?.call(
          AnalysisProgress(
            status: AnalysisStatus.analyzing,
            gameId: sequence.gameId,
            currentPly: position.positionIndex.clamp(0, totalPlies),
            totalPlies: totalPlies,
            totalPositions: totalPositions,
            completedPositions: entriesByIndex.length,
            currentMoveNumber: position.moveNumber,
            currentDepth: 0,
            currentEvaluation: terminalEval,
            estimatedRemainingTime: _estimateRemaining(
              newlyMeasuredEngineCalls: newlyMeasuredEngineCalls,
              newlyMeasuredMs: newlyMeasuredMs,
              remainingPositions: totalPositions - entriesByIndex.length,
            ),
            currentMoveLabel: _progressMoveLabel(sequence, position),
          ),
        );
        continue;
      }

      final activeLabel = _progressMoveLabel(sequence, position);
      final activePly = position.positionIndex < totalPlies
          ? position.positionIndex + 1
          : totalPlies;

      onProgress?.call(
        AnalysisProgress(
          status: AnalysisStatus.analyzing,
          gameId: sequence.gameId,
          currentPly: activePly,
          totalPlies: totalPlies,
          totalPositions: totalPositions,
          completedPositions: entriesByIndex.length,
          currentMoveNumber: position.moveNumber,
          currentDepth: 0,
          estimatedRemainingTime: _estimateRemaining(
            newlyMeasuredEngineCalls: newlyMeasuredEngineCalls,
            newlyMeasuredMs: newlyMeasuredMs,
            remainingPositions: totalPositions - entriesByIndex.length,
          ),
          currentMoveLabel: activeLabel,
        ),
      );

      final posWatch = Stopwatch()..start();
      StreamSubscription? progressSub;
      if (onProgress != null) {
        progressSub = engine.progressStream.listen((engineProgress) {
          if ((isCancelled?.call() ?? false) || (isPaused?.call() ?? false)) {
            return;
          }
          onProgress(
            AnalysisProgress(
              status: AnalysisStatus.analyzing,
              gameId: sequence.gameId,
              currentPly: activePly,
              totalPlies: totalPlies,
              totalPositions: totalPositions,
              completedPositions: entriesByIndex.length,
              currentMoveNumber: position.moveNumber,
              currentDepth: engineProgress.currentDepth,
              currentEvaluation: engineProgress.currentEvaluation,
              estimatedRemainingTime: _estimateRemaining(
                newlyMeasuredEngineCalls: newlyMeasuredEngineCalls,
                newlyMeasuredMs: newlyMeasuredMs,
                remainingPositions: totalPositions - entriesByIndex.length,
              ),
              currentMoveLabel: activeLabel,
            ),
          );
        });
      }

      final EngineEvaluation evaluation;
      try {
        evaluation = await engine.evaluatePosition(position.fen, configuration);
      } on EngineCancelledException {
        if (isPaused?.call() ?? false) {
          _emitCheckpoint(
            gameId: sequence.gameId,
            configuration: configuration,
            checkpointEvals: checkpointEvals,
            onCheckpoint: onCheckpoint,
          );
          throw const AnalysisPausedFailure();
        }
        throw const AnalysisCancelledFailure();
      } finally {
        await progressSub?.cancel();
      }

      posWatch.stop();
      if (evaluation.fen != position.fen) {
        throw EngineException(
          'Engine returned evaluation for mismatched FEN (expected ${position.fen}, got ${evaluation.fen}).',
        );
      }

      newlyMeasuredEngineCalls++;
      newlyMeasuredMs += posWatch.elapsedMilliseconds;

      entriesByIndex[position.positionIndex] = PositionAnalysisEntry(
        position: position,
        evaluation: evaluation,
        engineName: engine.engineName,
        engineVersion: engine.engineVersion,
        evaluatedAtUtc: evaluation.analyzedAtUtc,
      );
      checkpointEvals[position.positionIndex] = evaluation;

      _emitCheckpoint(
        gameId: sequence.gameId,
        configuration: configuration,
        checkpointEvals: checkpointEvals,
        onCheckpoint: onCheckpoint,
      );

      onProgress?.call(
        AnalysisProgress(
          status: AnalysisStatus.analyzing,
          gameId: sequence.gameId,
          currentPly: activePly,
          totalPlies: totalPlies,
          totalPositions: totalPositions,
          completedPositions: entriesByIndex.length,
          currentMoveNumber: position.moveNumber,
          currentDepth: evaluation.depth,
          currentEvaluation: evaluation,
          estimatedRemainingTime: _estimateRemaining(
            newlyMeasuredEngineCalls: newlyMeasuredEngineCalls,
            newlyMeasuredMs: newlyMeasuredMs,
            remainingPositions: totalPositions - entriesByIndex.length,
          ),
          currentMoveLabel: activeLabel,
        ),
      );
    }

    totalWatch.stop();

    final orderedEntries = <PositionAnalysisEntry>[
      for (var i = 0; i < totalPositions; i++) entriesByIndex[i]!,
    ];

    return PositionSequenceAnalysisResult(
      sequence: sequence,
      entries: List<PositionAnalysisEntry>.unmodifiable(orderedEntries),
      entriesByIndex: Map<int, PositionAnalysisEntry>.unmodifiable(
        entriesByIndex,
      ),
      configuration: configuration,
      engineName: engine.engineName,
      engineVersion: engine.engineVersion,
      elapsed: totalWatch.elapsed,
      isComplete: orderedEntries.length == totalPositions,
    );
  }

  /// Replays [game] to positions, runs Stockfish analysis, normalizes evaluations,
  /// classifies every move, and produces a complete [GameAnalysis].
  Future<GameAnalysis> analyzeGame({
    required ChessGame game,
    required ChessEngineService engine,
    required EngineConfiguration configuration,
    required bool Function() isCancelled,
    required void Function(AnalysisProgress progress) onProgress,
    bool Function()? isPaused,
    Map<int, EngineEvaluation>? resumedEvaluations,
    void Function(AnalysisCheckpoint checkpoint)? onCheckpoint,
  }) async {
    final trace = replayService.replayGameWithTrace(game);
    final sequence = trace.sequence;
    final chessPositions = trace.positions;

    final sequenceResult = await analyzePositionSequence(
      sequence: sequence,
      engine: engine,
      configuration: configuration,
      isCancelled: isCancelled,
      isPaused: isPaused,
      resumedEvaluations: resumedEvaluations,
      onCheckpoint: onCheckpoint,
      onProgress: onProgress,
    );

    final moveAnalyses = <MoveAnalysis>[];
    var whiteLossSum = 0;
    var whiteCount = 0;
    var blackLossSum = 0;
    var blackCount = 0;

    for (var i = 1; i < sequence.positions.length; i++) {
      final posBefore = sequence.positions[i - 1];
      final posAfter = sequence.positions[i];
      final chessBefore = chessPositions[i - 1];
      final chessAfter = chessPositions[i];

      final evalBefore = sequenceResult.entriesByIndex[i - 1]!.evaluation
          .toPositionEvaluation();
      final evalAfter = sequenceResult.entriesByIndex[i]!.evaluation
          .toPositionEvaluation();

      final mover = posAfter.playedBy ?? posBefore.sideToMove;
      final comparison = EvaluationComparisonService.compare(
        evalBefore: evalBefore,
        evalAfter: evalAfter,
        mover: mover,
        decisiveAdvantageCp: classifier.thresholds.decisiveAdvantageCp,
      );
      final cpLoss = comparison.centipawnLoss;

      var legalMoveCount = 0;
      for (final destinations in chessBefore.legalMoves.values) {
        legalMoveCount += destinations.size;
      }
      final isForcedMove = legalMoveCount == 1;

      final materialLostAfterReply = _detectMaterialSacrifice(
        fenBefore: posBefore.fen,
        positionAfter: chessAfter,
        mover: mover,
        evalAfter: evalAfter,
      );

      final classification = classifier.classify(
        mover: mover,
        playedMoveUci: posAfter.uciNotation ?? '',
        evalBefore: evalBefore,
        evalAfter: evalAfter,
        isMaterialSacrifice: materialLostAfterReply,
        isForcedMove: isForcedMove,
      );

      final bestMoveSan = _uciToSan(chessBefore, evalBefore.bestMoveUci);
      final explanation = MoveExplanationService.explain(
        classification: classification,
        comparison: comparison,
        bestMoveSan: bestMoveSan,
        isMaterialSacrifice: materialLostAfterReply,
        materialLostConfirmed:
            classification == MoveClassification.blunder &&
            materialLostAfterReply,
      );

      if (cpLoss != null) {
        if (mover == PlayerColor.white) {
          whiteLossSum += cpLoss;
          whiteCount++;
        } else {
          blackLossSum += cpLoss;
          blackCount++;
        }
      }

      final primaryPv = evalBefore.multiPvLines.isNotEmpty
          ? evalBefore.multiPvLines.first.movesUci
          : const <String>[];

      moveAnalyses.add(
        MoveAnalysis(
          gameId: game.id,
          positionIndex: posAfter.positionIndex,
          ply: i,
          moveNumber: posAfter.moveNumber,
          side: mover,
          fenBefore: posBefore.fen,
          fenAfter: posAfter.fen,
          playedMoveSan: posAfter.sanNotation ?? '',
          playedMoveUci: posAfter.uciNotation ?? '',
          bestMoveUci: evalBefore.bestMoveUci,
          bestMoveSan: bestMoveSan,
          evalBefore: evalBefore,
          evalAfter: evalAfter,
          centipawnLoss: cpLoss,
          classification: classification,
          alternatives: evalBefore.multiPvLines,
          principalVariation: List<String>.unmodifiable(primaryPv),
          analysisDepth: evalBefore.depth,
          forcedMateAvailable: comparison.forcedMateAvailable,
          forcedMateMissed: comparison.forcedMateMissed,
          outcomeProspectChanged: comparison.outcomeProspectChanged,
          explanation: explanation,
          isCheckmate: chessAfter.isCheckmate,
          isStalemate: chessAfter.isStalemate,
          isDraw: chessAfter.isStalemate || chessAfter.isInsufficientMaterial,
        ),
      );
    }

    final accuracy = AccuracyCalculator.calculate(moves: moveAnalyses);
    final insights = GameInsightsService.buildInsights(moves: moveAnalyses);

    return GameAnalysis(
      gameId: game.id,
      platform: game.platform,
      analyzedAtUtc: DateTime.now().toUtc(),
      engineName: sequenceResult.engineName,
      engineVersion: sequenceResult.engineVersion,
      configuration: configuration,
      moves: moveAnalyses,
      whiteAvgCpLoss: whiteCount > 0 ? whiteLossSum / whiteCount : null,
      blackAvgCpLoss: blackCount > 0 ? blackLossSum / blackCount : null,
      whiteAccuracy: accuracy.whiteAccuracy,
      blackAccuracy: accuracy.blackAccuracy,
      accuracyDisclaimer: accuracy.disclaimer,
      insights: insights,
      isComplete: sequenceResult.isComplete,
    );
  }

  void _checkControlSignals({
    required bool Function()? isCancelled,
    required bool Function()? isPaused,
    required String checkpointGameId,
    required EngineConfiguration configuration,
    required Map<int, EngineEvaluation> checkpointEvals,
    required void Function(AnalysisCheckpoint checkpoint)? onCheckpoint,
  }) {
    if (isCancelled?.call() ?? false) {
      throw const AnalysisCancelledFailure();
    }
    if (isPaused?.call() ?? false) {
      _emitCheckpoint(
        gameId: checkpointGameId,
        configuration: configuration,
        checkpointEvals: checkpointEvals,
        onCheckpoint: onCheckpoint,
      );
      throw const AnalysisPausedFailure();
    }
  }

  void _emitCheckpoint({
    required String gameId,
    required EngineConfiguration configuration,
    required Map<int, EngineEvaluation> checkpointEvals,
    required void Function(AnalysisCheckpoint checkpoint)? onCheckpoint,
  }) {
    if (onCheckpoint == null || checkpointEvals.isEmpty) return;
    onCheckpoint(
      AnalysisCheckpoint(
        gameId: gameId,
        configuration: configuration,
        evaluatedByIndex: Map<int, EngineEvaluation>.unmodifiable(
          checkpointEvals,
        ),
        savedAtUtc: DateTime.now().toUtc(),
      ),
    );
  }

  String _progressMoveLabel(
    GamePositionSequence sequence,
    GamePosition position,
  ) {
    if (position.isInitial && sequence.positions.length > 1) {
      return sequence.positions[1].moveLabel;
    }
    return position.moveLabel;
  }

  Duration? _estimateRemaining({
    required int newlyMeasuredEngineCalls,
    required int newlyMeasuredMs,
    required int remainingPositions,
  }) {
    if (remainingPositions <= 0) return Duration.zero;
    if (newlyMeasuredEngineCalls <= 0 || newlyMeasuredMs <= 0) return null;
    final avgMs = newlyMeasuredMs / newlyMeasuredEngineCalls;
    return Duration(milliseconds: (avgMs * remainingPositions).round());
  }

  String? _uciToSan(Position positionBefore, String? uci) {
    if (uci == null || uci.isEmpty) return null;
    final move = Move.fromUci(uci);
    if (move == null || !positionBefore.isLegal(move)) return null;
    try {
      return positionBefore.makeSan(move).$2;
    } catch (_) {
      return null;
    }
  }

  bool _detectMaterialSacrifice({
    required String fenBefore,
    required Position positionAfter,
    required PlayerColor mover,
    required PositionEvaluation evalAfter,
  }) {
    final replyUci = evalAfter.multiPvLines.isNotEmpty
        ? evalAfter.multiPvLines.first.primaryMoveUci
        : evalAfter.bestMoveUci;
    if (replyUci == null) return false;

    final replyMove = Move.fromUci(replyUci);
    if (replyMove == null || !positionAfter.isLegal(replyMove)) {
      return false;
    }

    final afterReplyPos = positionAfter.play(replyMove);
    final materialBefore = MoveClassifier.materialBalanceCp(fenBefore, mover);
    final materialAfterReply = MoveClassifier.materialBalanceCp(
      afterReplyPos.fen,
      mover,
    );
    return (materialBefore - materialAfterReply) >= 100;
  }
}
