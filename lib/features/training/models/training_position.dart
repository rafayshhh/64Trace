import 'package:flutter/foundation.dart';

import '../../../data/models/chess_game.dart';
import '../../../data/models/game_result.dart';
import '../../analysis/models/engine_configuration.dart';
import '../../analysis/models/move_classification.dart';
import '../../analysis/models/position_evaluation.dart';
import 'training_enums.dart';

/// A single verified position extracted from a locally stored & analyzed [ChessGame].
///
/// The board state before the mistake is [fen] (`move.fenBefore`).
@immutable
class TrainingPosition {
  const TrainingPosition({
    required this.positionId,
    required this.gameId,
    required this.analysisId,
    required this.game,
    required this.positionIndex,
    required this.ply,
    required this.moveNumber,
    required this.playerColor,
    required this.fen,
    required this.playedMoveSan,
    required this.playedMoveUci,
    required this.bestMoveUci,
    required this.evalBefore,
    required this.evalAfter,
    required this.classification,
    required this.engineName,
    required this.engineVersion,
    required this.configuration,
    this.bestMoveSan,
    this.centipawnLoss,
    this.principalVariation = const [],
    this.alternatives = const [],
    this.forcedMateAvailable = false,
    this.forcedMateMissed = false,
    this.outcomeProspectChanged = false,
    this.explanation,
    this.isOpeningPhase = false,
    this.isEndgamePhase = false,
    this.materialLostCp = 0,
    this.wasWinningBefore = false,
  });

  static String buildPositionId(String gameId, int positionIndex) =>
      '$gameId:p$positionIndex';

  final String positionId;
  final String gameId;
  final String analysisId;
  final ChessGame game;

  /// Position index (0-based pre-move index matching [GamePositionSequence] before [ply]).
  /// Navigating Analyzer to `positionIndex` displays the pre-mistake board (`fen`) or `ply` shows the played move;
  /// `ply` is the 1-based half-move index of the mistake itself.
  final int positionIndex;

  /// 1-based half-move index of the played move in the game.
  final int ply;
  final int moveNumber;
  final PlayerColor playerColor;

  /// Legal FEN prior to [playedMoveUci], where the puzzle solver is to move.
  final String fen;

  final String playedMoveSan;
  final String playedMoveUci;
  final String bestMoveUci;
  final String? bestMoveSan;
  final PositionEvaluation evalBefore;
  final PositionEvaluation evalAfter;
  final int? centipawnLoss;
  final MoveClassification classification;
  final List<String> principalVariation;
  final List<PvLine> alternatives;
  final bool forcedMateAvailable;
  final bool forcedMateMissed;
  final bool outcomeProspectChanged;
  final String? explanation;
  final String engineName;
  final String engineVersion;
  final EngineConfiguration configuration;

  /// True when the mistake occurred within the first 20 half-moves (10 full moves).
  final bool isOpeningPhase;

  /// True when FEN inspection confirms simplified endgame material (`<= 6` pieces or `<= 1200 cp` non-king/pawn material).
  final bool isEndgamePhase;

  /// Immediate non-negative material drop in centipawns from [playerColor]'s POV after the played move.
  final int materialLostCp;

  /// True when the mover had a decisive winning advantage (`>= 200 cp` or forced mate) before the move.
  final bool wasWinningBefore;

  DateTime get gameTimestampUtc =>
      (game.playedAtUtc ?? game.importedAtUtc).toUtc();

  int get severityScore {
    var base = centipawnLoss ?? 0;
    if (classification == MoveClassification.missedWin || forcedMateMissed) {
      base += 400;
    } else if (classification == MoveClassification.blunder) {
      base += 300;
    } else if (classification == MoveClassification.mistake) {
      base += 150;
    } else if (classification == MoveClassification.inaccuracy) {
      base += 50;
    }
    if (outcomeProspectChanged) base += 100;
    return base;
  }

  bool get isMissedOpportunity =>
      classification == MoveClassification.missedWin || forcedMateMissed;

  bool get isCoreMistake =>
      classification == MoveClassification.blunder ||
      classification == MoveClassification.mistake ||
      classification == MoveClassification.missedWin ||
      forcedMateMissed;

  String get whiteVsBlackTitle =>
      '${game.white.username} vs ${game.black.username}';
}

/// Recurring improvement insight backed strictly by >= 2 verified positions.
@immutable
class ImprovementOpportunity {
  const ImprovementOpportunity({
    required this.category,
    required this.occurrenceCount,
    required this.summary,
    required this.supportingPositionIds,
    required this.recommendedMode,
  });

  final ImprovementCategory category;
  final int occurrenceCount;
  final String summary;
  final List<String> supportingPositionIds;
  final TrainingMode recommendedMode;
}

/// Aggregated statistics displayed on [TrainingCenterScreen] derived solely from real records.
@immutable
class TrainingDashboardMetrics {
  const TrainingDashboardMetrics({
    required this.totalImportedGames,
    required this.analyzedGamesCount,
    required this.totalPositionsReviewed,
    required this.inaccuraciesCount,
    required this.mistakesCount,
    required this.blundersCount,
    required this.missedWinsCount,
    required this.eligibleTrainingPositionsCount,
    required this.duePositionsCount,
    required this.completedSessionsCount,
    required this.totalAttemptsCount,
    required this.solvedAttemptsCount,
    required this.opportunities,
  });

  final int totalImportedGames;
  final int analyzedGamesCount;
  final int totalPositionsReviewed;
  final int inaccuraciesCount;
  final int mistakesCount;
  final int blundersCount;
  final int missedWinsCount;
  final int eligibleTrainingPositionsCount;
  final int duePositionsCount;
  final int completedSessionsCount;
  final int totalAttemptsCount;
  final int solvedAttemptsCount;
  final List<ImprovementOpportunity> opportunities;

  bool get hasAnalyzedData =>
      analyzedGamesCount > 0 && totalPositionsReviewed > 0;

  double? get practiceSolveRate =>
      totalAttemptsCount == 0 ? null : solvedAttemptsCount / totalAttemptsCount;
}
