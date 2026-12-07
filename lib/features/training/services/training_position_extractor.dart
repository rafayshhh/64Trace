import 'package:dartchess_webok/dartchess_webok.dart';

import '../../../data/models/chess_game.dart';
import '../../../data/models/game_result.dart';
import '../../analysis/models/game_analysis.dart';
import '../../analysis/models/move_analysis.dart';
import '../../analysis/models/move_classification.dart';
import '../../analysis/services/evaluation_normalizer.dart';
import '../models/training_enums.dart';
import '../models/training_position.dart';
import '../models/training_records.dart';

/// Extracts verified, legally replayable training positions and dashboard insights
/// strictly from locally persisted [ChessGame] and [GameAnalysis] records.
class TrainingPositionExtractor {
  const TrainingPositionExtractor();

  static const int _openingMaxPly = 20;

  /// Extracts all eligible mistake / missed-opportunity positions across [games].
  ///
  /// Games without a valid [GameAnalysis] or with invalid FEN / illegal best moves
  /// are skipped safely without throwing or fabricating positions.
  List<TrainingPosition> extractPositions({
    required List<ChessGame> games,
    required GameAnalysis? Function(String gameId) analysisLookup,
  }) {
    final extracted = <TrainingPosition>[];

    for (final game in games) {
      // Exclude games with ambiguous ownership so opponent moves are never
      // attributed to the user.
      if (game.playerColor == null) continue;
      final analysis = analysisLookup(game.id);
      if (analysis == null || analysis.moves.isEmpty) continue;

      for (final move in analysis.moves) {
        if (move.side != game.playerColor) {
          continue;
        }
        if (!_isEligibleClassification(move)) continue;

        final validated = _validateAndBuildPosition(
          game: game,
          analysis: analysis,
          move: move,
        );
        if (validated != null) {
          extracted.add(validated);
        }
      }
    }

    extracted.sort((a, b) {
      final timeCmp = b.gameTimestampUtc.compareTo(a.gameTimestampUtc);
      if (timeCmp != 0) return timeCmp;
      return a.ply.compareTo(b.ply);
    });
    return extracted;
  }

  /// Computes strictly grounded [TrainingDashboardMetrics] and verified
  /// recurring [ImprovementOpportunity] findings from stored records.
  TrainingDashboardMetrics computeMetrics({
    required List<ChessGame> games,
    required GameAnalysis? Function(String gameId) analysisLookup,
    required List<TrainingPosition> positions,
    required List<TrainingSessionRecord> sessions,
    required List<TrainingAttempt> attempts,
    required Map<String, PositionReviewRecord> reviewByPositionId,
    DateTime? nowUtc,
  }) {
    final utcNow = (nowUtc ?? DateTime.now()).toUtc();
    var analyzedGamesCount = 0;
    var totalPositionsReviewed = 0;
    var inaccuraciesCount = 0;
    var mistakesCount = 0;
    var blundersCount = 0;
    var missedWinsCount = 0;

    for (final game in games) {
      final analysis = analysisLookup(game.id);
      if (analysis == null || analysis.moves.isEmpty) continue;
      analyzedGamesCount++;

      for (final move in analysis.moves) {
        if (game.playerColor != null && move.side != game.playerColor) {
          continue;
        }
        totalPositionsReviewed++;
        switch (move.classification) {
          case MoveClassification.inaccuracy:
            inaccuraciesCount++;
          case MoveClassification.mistake:
            mistakesCount++;
          case MoveClassification.blunder:
            blundersCount++;
          case MoveClassification.missedWin:
            missedWinsCount++;
          default:
            break;
        }
      }
    }

    var dueCount = 0;
    for (final pos in positions) {
      final review = reviewByPositionId[pos.positionId];
      if (review == null || review.isDueAt(utcNow)) {
        dueCount++;
      }
    }

    final solvedAttempts = attempts.where((a) => a.outcome.isPass).length;
    final opportunities = _buildImprovementOpportunities(positions);

    return TrainingDashboardMetrics(
      totalImportedGames: games.length,
      analyzedGamesCount: analyzedGamesCount,
      totalPositionsReviewed: totalPositionsReviewed,
      inaccuraciesCount: inaccuraciesCount,
      mistakesCount: mistakesCount,
      blundersCount: blundersCount,
      missedWinsCount: missedWinsCount,
      eligibleTrainingPositionsCount: positions.length,
      duePositionsCount: dueCount,
      completedSessionsCount: sessions.length,
      totalAttemptsCount: attempts.length,
      solvedAttemptsCount: solvedAttempts,
      opportunities: opportunities,
    );
  }

  static bool _isEligibleClassification(MoveAnalysis move) {
    if (move.classification == MoveClassification.forced ||
        move.classification == MoveClassification.unknown) {
      return false;
    }
    return move.classification == MoveClassification.inaccuracy ||
        move.classification == MoveClassification.mistake ||
        move.classification == MoveClassification.blunder ||
        move.classification == MoveClassification.missedWin ||
        move.forcedMateMissed;
  }

  TrainingPosition? _validateAndBuildPosition({
    required ChessGame game,
    required GameAnalysis analysis,
    required MoveAnalysis move,
  }) {
    final bestUci = move.bestMoveUci?.trim();
    if (bestUci == null || bestUci.isEmpty) return null;

    Position posBefore;
    Position? posAfter;
    try {
      posBefore = Position.setupPosition(
        Rule.chess,
        Setup.parseFen(move.fenBefore),
      );
      if (move.fenAfter.isNotEmpty) {
        posAfter = Position.setupPosition(
          Rule.chess,
          Setup.parseFen(move.fenAfter),
        );
      }
    } catch (_) {
      return null;
    }

    if (posBefore.isGameOver) return null;
    final expectedTurn = move.side == PlayerColor.white
        ? Side.white
        : Side.black;
    if (posBefore.turn != expectedTurn) return null;

    final bestMove = Move.fromUci(bestUci);
    if (bestMove == null || !posBefore.isLegal(bestMove)) return null;

    String? bestSan = move.bestMoveSan;
    if (bestSan == null || bestSan.trim().isEmpty) {
      final (_, san) = posBefore.makeSan(bestMove);
      bestSan = san;
    }

    // Pre-move 0-based board index corresponding to move.ply (1-based).
    final preMovePositionIndex = (move.positionIndex - 1).clamp(0, move.ply);

    final statsBefore = _BoardMaterialStats.fromBoard(posBefore.board);
    final materialLostCp = posAfter == null
        ? 0
        : _computeImmediateMaterialDrop(
            before: statsBefore,
            after: _BoardMaterialStats.fromBoard(posAfter.board),
            mover: move.side,
          );

    final isOpeningPhase = move.ply <= _openingMaxPly;
    final isEndgamePhase =
        statsBefore.totalPieces <= 6 || statsBefore.nonKingPawnCp <= 1200;

    final anchoredBefore = EvaluationNormalizer.toAnchoredScoreCp(
      move.evalBefore,
      move.side,
    );
    final wasWinningBefore =
        move.forcedMateAvailable ||
        (anchoredBefore != null && anchoredBefore >= 200);

    return TrainingPosition(
      positionId: TrainingPosition.buildPositionId(
        game.id,
        preMovePositionIndex,
      ),
      gameId: game.id,
      analysisId: analysis.analysisId,
      game: game,
      positionIndex: preMovePositionIndex,
      ply: move.ply,
      moveNumber: move.moveNumber,
      playerColor: move.side,
      fen: move.fenBefore,
      playedMoveSan: move.playedMoveSan,
      playedMoveUci: move.playedMoveUci,
      bestMoveUci: bestMove.uci,
      bestMoveSan: bestSan,
      evalBefore: move.evalBefore,
      evalAfter: move.evalAfter,
      centipawnLoss: move.centipawnLoss,
      classification: move.classification,
      principalVariation: move.principalVariation,
      alternatives: move.alternatives,
      forcedMateAvailable: move.forcedMateAvailable,
      forcedMateMissed: move.forcedMateMissed,
      outcomeProspectChanged: move.outcomeProspectChanged,
      explanation: move.explanation,
      engineName: analysis.engineName,
      engineVersion: analysis.engineVersion,
      configuration: analysis.configuration,
      isOpeningPhase: isOpeningPhase,
      isEndgamePhase: isEndgamePhase,
      materialLostCp: materialLostCp,
      wasWinningBefore: wasWinningBefore,
    );
  }

  static int _computeImmediateMaterialDrop({
    required _BoardMaterialStats before,
    required _BoardMaterialStats after,
    required PlayerColor mover,
  }) {
    final balanceBefore = mover == PlayerColor.white
        ? before.whiteCp - before.blackCp
        : before.blackCp - before.whiteCp;
    final balanceAfter = mover == PlayerColor.white
        ? after.whiteCp - after.blackCp
        : after.blackCp - after.whiteCp;
    final drop = balanceBefore - balanceAfter;
    return drop > 0 ? drop : 0;
  }

  static List<ImprovementOpportunity> _buildImprovementOpportunities(
    List<TrainingPosition> positions,
  ) {
    final missedMates = <String>[];
    final tacticalMaterial = <String>[];
    final unconvertedWins = <String>[];
    final openingErrors = <String>[];
    final endgameErrors = <String>[];
    final repeatedDrops = <String>[];

    for (final p in positions) {
      if (p.forcedMateMissed) {
        missedMates.add(p.positionId);
      }
      if (p.materialLostCp >= 200 ||
          (p.classification == MoveClassification.blunder &&
              (p.centipawnLoss ?? 0) >= 250)) {
        tacticalMaterial.add(p.positionId);
      }
      if (p.wasWinningBefore &&
          (p.classification == MoveClassification.missedWin ||
              p.outcomeProspectChanged)) {
        unconvertedWins.add(p.positionId);
      }
      if (p.isOpeningPhase &&
          (p.classification == MoveClassification.inaccuracy ||
              p.classification == MoveClassification.mistake ||
              p.classification == MoveClassification.blunder)) {
        openingErrors.add(p.positionId);
      }
      if (p.isEndgamePhase &&
          (p.classification == MoveClassification.mistake ||
              p.classification == MoveClassification.blunder ||
              p.classification == MoveClassification.missedWin)) {
        endgameErrors.add(p.positionId);
      }
      if ((p.centipawnLoss ?? 0) >= 200) {
        repeatedDrops.add(p.positionId);
      }
    }

    final list = <ImprovementOpportunity>[];

    if (missedMates.length >= 2) {
      list.add(
        ImprovementOpportunity(
          category: ImprovementCategory.missedCheckmates,
          occurrenceCount: missedMates.length,
          summary:
              'Missed ${missedMates.length} forced checkmate opportunities across analyzed games.',
          supportingPositionIds: missedMates,
          recommendedMode: TrainingMode.missedOpportunities,
        ),
      );
    }
    if (unconvertedWins.length >= 2) {
      list.add(
        ImprovementOpportunity(
          category: ImprovementCategory.unconvertedWins,
          occurrenceCount: unconvertedWins.length,
          summary:
              '${unconvertedWins.length} winning positions shifted away after imprecise continuation.',
          supportingPositionIds: unconvertedWins,
          recommendedMode: TrainingMode.missedOpportunities,
        ),
      );
    }
    if (tacticalMaterial.length >= 2) {
      list.add(
        ImprovementOpportunity(
          category: ImprovementCategory.tacticalOversights,
          occurrenceCount: tacticalMaterial.length,
          summary:
              '${tacticalMaterial.length} blunders or material drops of 2+ pawns observed in analyzed games.',
          supportingPositionIds: tacticalMaterial,
          recommendedMode: TrainingMode.mistakeReview,
        ),
      );
    }
    if (openingErrors.length >= 2) {
      list.add(
        ImprovementOpportunity(
          category: ImprovementCategory.openingErrors,
          occurrenceCount: openingErrors.length,
          summary:
              '${openingErrors.length} early-game errors within the first 10 moves.',
          supportingPositionIds: openingErrors,
          recommendedMode: TrainingMode.openingReview,
        ),
      );
    }
    if (endgameErrors.length >= 2) {
      list.add(
        ImprovementOpportunity(
          category: ImprovementCategory.endgameErrors,
          occurrenceCount: endgameErrors.length,
          summary:
              '${endgameErrors.length} simplified endgame mistakes or missed wins.',
          supportingPositionIds: endgameErrors,
          recommendedMode: TrainingMode.mistakeReview,
        ),
      );
    }
    if (repeatedDrops.length >= 2 && tacticalMaterial.length < 2) {
      list.add(
        ImprovementOpportunity(
          category: ImprovementCategory.repeatedEvalDrops,
          occurrenceCount: repeatedDrops.length,
          summary:
              '${repeatedDrops.length} moves caused evaluation drops of 2.00+ pawns.',
          supportingPositionIds: repeatedDrops,
          recommendedMode: TrainingMode.mistakeReview,
        ),
      );
    }

    list.sort((a, b) => b.occurrenceCount.compareTo(a.occurrenceCount));
    return list;
  }
}

class _BoardMaterialStats {
  const _BoardMaterialStats({
    required this.totalPieces,
    required this.whiteCp,
    required this.blackCp,
    required this.nonKingPawnCp,
  });

  final int totalPieces;
  final int whiteCp;
  final int blackCp;
  final int nonKingPawnCp;

  factory _BoardMaterialStats.fromBoard(Board board) {
    var total = 0;
    var whiteCp = 0;
    var blackCp = 0;
    var nonKingPawn = 0;

    for (var sq = 0; sq < 64; sq++) {
      final piece = board.pieceAt(sq);
      if (piece == null) continue;
      total++;
      final val = switch (piece.role) {
        Role.pawn => 100,
        Role.knight => 320,
        Role.bishop => 330,
        Role.rook => 500,
        Role.queen => 900,
        Role.king => 0,
      };
      if (piece.color == Side.white) {
        whiteCp += val;
      } else {
        blackCp += val;
      }
      if (piece.role != Role.king && piece.role != Role.pawn) {
        nonKingPawn += val;
      }
    }

    return _BoardMaterialStats(
      totalPieces: total,
      whiteCp: whiteCp,
      blackCp: blackCp,
      nonKingPawnCp: nonKingPawn,
    );
  }
}
