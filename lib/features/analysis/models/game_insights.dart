import 'package:flutter/foundation.dart';

import '../../../data/models/game_result.dart';
import 'move_classification.dart';
import 'position_evaluation.dart';

/// A pivotal move or turning point identified during post-game evaluation analysis.
@immutable
class CriticalMoment {
  const CriticalMoment({
    required this.ply,
    required this.moveNumber,
    required this.playerColor,
    required this.movePlayed,
    required this.evalBefore,
    required this.evalAfter,
    required this.classification,
    required this.swingCp,
    required this.shortExplanation,
    required this.positionFen,
    required this.fenAfter,
    this.isTurningPoint = false,
  });

  final int ply;
  final int moveNumber;
  final PlayerColor playerColor;
  final String movePlayed;
  final PositionEvaluation evalBefore;
  final PositionEvaluation evalAfter;
  final MoveClassification classification;
  final int swingCp;
  final String shortExplanation;
  final String positionFen;
  final String fenAfter;
  final bool isTurningPoint;

  Map<String, dynamic> toJson() => {
    'ply': ply,
    'moveNumber': moveNumber,
    'playerColor': playerColor.name,
    'movePlayed': movePlayed,
    'evalBefore': evalBefore.toJson(),
    'evalAfter': evalAfter.toJson(),
    'classification': classification.name,
    'swingCp': swingCp,
    'shortExplanation': shortExplanation,
    'positionFen': positionFen,
    'fenAfter': fenAfter,
    'isTurningPoint': isTurningPoint,
  };

  factory CriticalMoment.fromJson(Map<String, dynamic> json) {
    return CriticalMoment(
      ply: json['ply'] as int,
      moveNumber: json['moveNumber'] as int,
      playerColor: PlayerColor.values.byName(json['playerColor'] as String),
      movePlayed: json['movePlayed'] as String,
      evalBefore: PositionEvaluation.fromJson(
        json['evalBefore'] as Map<String, dynamic>,
      ),
      evalAfter: PositionEvaluation.fromJson(
        json['evalAfter'] as Map<String, dynamic>,
      ),
      classification: MoveClassification.values.byName(
        (json['classification'] as String?) ?? MoveClassification.unknown.name,
      ),
      swingCp: (json['swingCp'] as int?) ?? 0,
      shortExplanation: (json['shortExplanation'] as String?) ?? '',
      positionFen: json['positionFen'] as String,
      fenAfter: (json['fenAfter'] as String?) ?? '',
      isTurningPoint: (json['isTurningPoint'] as bool?) ?? false,
    );
  }
}

/// Game-level tactical and quality metrics aggregated from classified moves.
@immutable
class GameInsights {
  const GameInsights({
    required this.totalMovesAnalyzed,
    this.brilliantMoves = 0,
    this.greatMoves = 0,
    this.bestMoves = 0,
    this.excellentMoves = 0,
    this.goodMoves = 0,
    this.inaccuracies = 0,
    this.mistakes = 0,
    this.blunders = 0,
    this.missedWins = 0,
    this.forcedMoves = 0,
    this.biggestEvaluationSwingCp = 0,
    this.biggestSwingMoveNumber,
    this.biggestSwingPlayer,
    this.criticalMoments = const [],
    this.majorTurningPoints = const [],
  });

  final int totalMovesAnalyzed;
  final int brilliantMoves;
  final int greatMoves;
  final int bestMoves;
  final int excellentMoves;
  final int goodMoves;
  final int inaccuracies;
  final int mistakes;
  final int blunders;
  final int missedWins;
  final int forcedMoves;
  final int biggestEvaluationSwingCp;
  final int? biggestSwingMoveNumber;
  final PlayerColor? biggestSwingPlayer;
  final List<CriticalMoment> criticalMoments;
  final List<CriticalMoment> majorTurningPoints;

  Map<String, dynamic> toJson() => {
    'totalMovesAnalyzed': totalMovesAnalyzed,
    'brilliantMoves': brilliantMoves,
    'greatMoves': greatMoves,
    'bestMoves': bestMoves,
    'excellentMoves': excellentMoves,
    'goodMoves': goodMoves,
    'inaccuracies': inaccuracies,
    'mistakes': mistakes,
    'blunders': blunders,
    'missedWins': missedWins,
    'forcedMoves': forcedMoves,
    'biggestEvaluationSwingCp': biggestEvaluationSwingCp,
    'biggestSwingMoveNumber': biggestSwingMoveNumber,
    'biggestSwingPlayer': biggestSwingPlayer?.name,
    'criticalMoments': criticalMoments.map((m) => m.toJson()).toList(),
    'majorTurningPoints': majorTurningPoints.map((m) => m.toJson()).toList(),
  };

  factory GameInsights.fromJson(Map<String, dynamic> json) {
    final swingPlayerRaw = json['biggestSwingPlayer'] as String?;
    return GameInsights(
      totalMovesAnalyzed: (json['totalMovesAnalyzed'] as int?) ?? 0,
      brilliantMoves: (json['brilliantMoves'] as int?) ?? 0,
      greatMoves: (json['greatMoves'] as int?) ?? 0,
      bestMoves: (json['bestMoves'] as int?) ?? 0,
      excellentMoves: (json['excellentMoves'] as int?) ?? 0,
      goodMoves: (json['goodMoves'] as int?) ?? 0,
      inaccuracies: (json['inaccuracies'] as int?) ?? 0,
      mistakes: (json['mistakes'] as int?) ?? 0,
      blunders: (json['blunders'] as int?) ?? 0,
      missedWins: (json['missedWins'] as int?) ?? 0,
      forcedMoves: (json['forcedMoves'] as int?) ?? 0,
      biggestEvaluationSwingCp: (json['biggestEvaluationSwingCp'] as int?) ?? 0,
      biggestSwingMoveNumber: json['biggestSwingMoveNumber'] as int?,
      biggestSwingPlayer: swingPlayerRaw != null
          ? PlayerColor.values.byName(swingPlayerRaw)
          : null,
      criticalMoments: (json['criticalMoments'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(CriticalMoment.fromJson)
          .toList(),
      majorTurningPoints:
          (json['majorTurningPoints'] as List<dynamic>? ?? const [])
              .whereType<Map<String, dynamic>>()
              .map(CriticalMoment.fromJson)
              .toList(),
    );
  }
}
