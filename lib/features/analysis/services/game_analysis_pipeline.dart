import 'package:dartchess_webok/dartchess_webok.dart';

import '../../../core/errors/app_failure.dart';
import '../../../data/models/chess_game.dart';
import '../../../data/models/game_result.dart';
import '../models/analysis_progress.dart';
import '../models/engine_configuration.dart';
import '../models/game_analysis.dart';
import '../models/move_analysis.dart';
import '../models/position_evaluation.dart';
import 'chess_engine.dart';
import 'evaluation_normalizer.dart';
import 'move_classifier.dart';
import 'pgn_position_reconstructor.dart';

/// Orchestrates local PGN reconstruction, Stockfish evaluation, CPL normalization,
/// and move classification for a single [ChessGame].
class GameAnalysisPipeline {
  const GameAnalysisPipeline({
    this.reconstructor = const PgnPositionReconstructor(),
    this.classifier = const MoveClassifier(),
  });

  final PgnPositionReconstructor reconstructor;
  final MoveClassifier classifier;

  Future<GameAnalysis> analyzeGame({
    required ChessGame game,
    required ChessEngine engine,
    required EngineConfiguration configuration,
    required bool Function() isCancelled,
    required void Function(AnalysisProgress progress) onProgress,
  }) async {
    final reconstructed = reconstructor.reconstruct(game);
    final plies = reconstructed.plies;

    if (engine.status != EngineStatus.ready) {
      onProgress(
        AnalysisProgress(
          status: AnalysisStatus.initializingEngine,
          gameId: game.id,
          totalPlies: plies.length,
        ),
      );
      await engine.initialize();
    }

    if (isCancelled()) {
      throw const AnalysisCancelledFailure();
    }

    // Evaluate N+1 positions so eval[i] is evalBefore(ply i) and eval[i+1] is evalAfter(ply i).
    final positionEvals = <PositionEvaluation>[];
    final totalPositions = plies.length + 1;

    for (var i = 0; i < totalPositions; i++) {
      if (isCancelled()) {
        await engine.stop();
        throw const AnalysisCancelledFailure();
      }

      if (i < plies.length) {
        final ply = plies[i];
        onProgress(
          AnalysisProgress(
            status: AnalysisStatus.analyzing,
            gameId: game.id,
            currentPly: i + 1,
            totalPlies: plies.length,
            currentMoveLabel:
                '${ply.moveNumber}${ply.side == PlayerColor.white ? '.' : '...'} ${ply.playedMoveSan}',
          ),
        );
        final eval = await engine.analyzePosition(ply.fenBefore, configuration);
        positionEvals.add(eval);
      } else {
        final finalPos = reconstructed.finalPosition;
        if (finalPos.isCheckmate) {
          final matedSide = finalPos.turn == Side.white
              ? PlayerColor.white
              : PlayerColor.black;
          positionEvals.add(
            PositionEvaluation(isTerminal: true, matedSide: matedSide),
          );
        } else if (finalPos.isStalemate || finalPos.isInsufficientMaterial) {
          positionEvals.add(
            const PositionEvaluation(whiteCp: 0, isTerminal: true),
          );
        } else {
          final eval = await engine.analyzePosition(
            plies.last.fenAfter,
            configuration,
          );
          positionEvals.add(eval);
        }
      }
    }

    final moveAnalyses = <MoveAnalysis>[];
    var whiteLossSum = 0;
    var whiteCount = 0;
    var blackLossSum = 0;
    var blackCount = 0;

    for (var i = 0; i < plies.length; i++) {
      final ply = plies[i];
      final evalBefore = positionEvals[i];
      final evalAfter = positionEvals[i + 1];

      final cpLoss = EvaluationNormalizer.computeCentipawnLoss(
        evalBefore: evalBefore,
        evalAfter: evalAfter,
        mover: ply.side,
      );

      final isSacrifice = _detectMaterialSacrifice(
        ply: ply,
        evalAfter: evalAfter,
      );

      final classification = classifier.classify(
        mover: ply.side,
        playedMoveUci: ply.playedMoveUci,
        evalBefore: evalBefore,
        evalAfter: evalAfter,
        isMaterialSacrifice: isSacrifice,
      );

      if (cpLoss != null) {
        if (ply.side == PlayerColor.white) {
          whiteLossSum += cpLoss;
          whiteCount++;
        } else {
          blackLossSum += cpLoss;
          blackCount++;
        }
      }

      moveAnalyses.add(
        MoveAnalysis(
          ply: ply.ply,
          moveNumber: ply.moveNumber,
          side: ply.side,
          fenBefore: ply.fenBefore,
          fenAfter: ply.fenAfter,
          playedMoveSan: ply.playedMoveSan,
          playedMoveUci: ply.playedMoveUci,
          bestMoveUci: evalBefore.bestMoveUci,
          bestMoveSan: ply.uciToSan(evalBefore.bestMoveUci),
          evalBefore: evalBefore,
          evalAfter: evalAfter,
          centipawnLoss: cpLoss,
          classification: classification,
          alternatives: evalBefore.multiPvLines,
          isCheckmate: ply.isCheckmate,
          isStalemate: ply.isStalemate,
          isDraw: ply.isDraw,
        ),
      );
    }

    return GameAnalysis(
      gameId: game.id,
      platform: game.platform,
      analyzedAtUtc: DateTime.now().toUtc(),
      engineName: engine.engineName,
      engineVersion: engine.engineVersion,
      configuration: configuration,
      moves: moveAnalyses,
      whiteAvgCpLoss: whiteCount > 0 ? whiteLossSum / whiteCount : null,
      blackAvgCpLoss: blackCount > 0 ? blackLossSum / blackCount : null,
      isComplete: true,
    );
  }

  /// Checks whether the mover gave up material on [ply] after the opponent's
  /// top PV reply from [evalAfter].
  bool _detectMaterialSacrifice({
    required ReconstructedPly ply,
    required PositionEvaluation evalAfter,
  }) {
    final replyUci = evalAfter.multiPvLines.isNotEmpty
        ? evalAfter.multiPvLines.first.primaryMoveUci
        : evalAfter.bestMoveUci;
    if (replyUci == null) return false;

    final replyMove = Move.fromUci(replyUci);
    if (replyMove == null || !ply.positionAfter.isLegal(replyMove)) {
      return false;
    }

    final afterReplyPos = ply.positionAfter.play(replyMove);
    final materialBefore = MoveClassifier.materialBalanceCp(
      ply.fenBefore,
      ply.side,
    );
    final materialAfterReply = MoveClassifier.materialBalanceCp(
      afterReplyPos.fen,
      ply.side,
    );

    // At least a pawn (~100 cp) sacrificed after opponent's best reply.
    return materialBefore - materialAfterReply >= 100;
  }
}
