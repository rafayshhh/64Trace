import '../../../data/models/game_result.dart';
import 'move_classification.dart';
import 'position_evaluation.dart';

/// Complete analysis for a single half-move (ply) in a game.
class MoveAnalysis {
  const MoveAnalysis({
    required this.ply,
    required this.moveNumber,
    required this.side,
    required this.fenBefore,
    required this.fenAfter,
    required this.playedMoveSan,
    required this.playedMoveUci,
    required this.evalBefore,
    required this.evalAfter,
    required this.classification,
    this.bestMoveUci,
    this.bestMoveSan,
    this.centipawnLoss,
    this.alternatives = const [],
    this.isCheckmate = false,
    this.isStalemate = false,
    this.isDraw = false,
  });

  /// 1-based half-move index.
  final int ply;

  /// 1-based full-move number.
  final int moveNumber;

  final PlayerColor side;
  final String fenBefore;
  final String fenAfter;
  final String playedMoveSan;
  final String playedMoveUci;
  final String? bestMoveUci;
  final String? bestMoveSan;

  final PositionEvaluation evalBefore;
  final PositionEvaluation evalAfter;

  /// Non-negative centipawn loss from the mover's perspective.
  final int? centipawnLoss;

  final MoveClassification classification;
  final List<PvLine> alternatives;
  final bool isCheckmate;
  final bool isStalemate;
  final bool isDraw;

  Map<String, dynamic> toJson() => {
    'ply': ply,
    'moveNumber': moveNumber,
    'side': side.name,
    'fenBefore': fenBefore,
    'fenAfter': fenAfter,
    'playedMoveSan': playedMoveSan,
    'playedMoveUci': playedMoveUci,
    'bestMoveUci': bestMoveUci,
    'bestMoveSan': bestMoveSan,
    'evalBefore': evalBefore.toJson(),
    'evalAfter': evalAfter.toJson(),
    'centipawnLoss': centipawnLoss,
    'classification': classification.name,
    'alternatives': alternatives.map((a) => a.toJson()).toList(),
    'isCheckmate': isCheckmate,
    'isStalemate': isStalemate,
    'isDraw': isDraw,
  };

  factory MoveAnalysis.fromJson(Map<String, dynamic> json) {
    return MoveAnalysis(
      ply: json['ply'] as int,
      moveNumber: json['moveNumber'] as int,
      side: PlayerColor.values.byName(json['side'] as String),
      fenBefore: json['fenBefore'] as String,
      fenAfter: json['fenAfter'] as String,
      playedMoveSan: json['playedMoveSan'] as String,
      playedMoveUci: json['playedMoveUci'] as String,
      bestMoveUci: json['bestMoveUci'] as String?,
      bestMoveSan: json['bestMoveSan'] as String?,
      evalBefore: PositionEvaluation.fromJson(
        json['evalBefore'] as Map<String, dynamic>,
      ),
      evalAfter: PositionEvaluation.fromJson(
        json['evalAfter'] as Map<String, dynamic>,
      ),
      centipawnLoss: json['centipawnLoss'] as int?,
      classification: MoveClassification.values.byName(
        (json['classification'] as String?) ?? MoveClassification.unknown.name,
      ),
      alternatives: (json['alternatives'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(PvLine.fromJson)
          .toList(),
      isCheckmate: (json['isCheckmate'] as bool?) ?? false,
      isStalemate: (json['isStalemate'] as bool?) ?? false,
      isDraw: (json['isDraw'] as bool?) ?? false,
    );
  }
}
