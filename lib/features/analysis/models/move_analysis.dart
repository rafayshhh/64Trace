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
    this.gameId = '',
    int? positionIndex,
    this.bestMoveUci,
    this.bestMoveSan,
    this.centipawnLoss,
    this.alternatives = const [],
    this.principalVariation = const [],
    this.analysisDepth = 0,
    this.forcedMateAvailable = false,
    this.forcedMateMissed = false,
    this.outcomeProspectChanged = false,
    this.explanation,
    this.isCheckmate = false,
    this.isStalemate = false,
    this.isDraw = false,
  }) : positionIndex = positionIndex ?? ply;

  /// Owning game identifier.
  final String gameId;

  /// Deterministic index of the resulting position (`1..totalHalfMoves`).
  final int positionIndex;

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

  /// Primary principal variation UCI sequence from [evalBefore].
  final List<String> principalVariation;

  /// Search depth reached when evaluating the position prior to this move.
  final int analysisDepth;

  /// True when the mover had a forced checkmate available before this move.
  final bool forcedMateAvailable;

  /// True when a forced checkmate for the mover was missed on this move.
  final bool forcedMateMissed;

  /// True when this move shifted the game's outcome prospects (winning/equal/losing).
  final bool outcomeProspectChanged;

  /// Grounded natural-language explanation generated from verified evaluation evidence.
  final String? explanation;

  final bool isCheckmate;
  final bool isStalemate;
  final bool isDraw;

  PlayerColor get playerColor => side;
  String get sanNotation => playedMoveSan;
  String get uciNotation => playedMoveUci;
  String? get bestMove => bestMoveUci;
  String get playedMove => playedMoveUci;

  Map<String, dynamic> toJson() => {
    'gameId': gameId,
    'positionIndex': positionIndex,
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
    'principalVariation': principalVariation,
    'analysisDepth': analysisDepth,
    'forcedMateAvailable': forcedMateAvailable,
    'forcedMateMissed': forcedMateMissed,
    'outcomeProspectChanged': outcomeProspectChanged,
    'explanation': explanation,
    'isCheckmate': isCheckmate,
    'isStalemate': isStalemate,
    'isDraw': isDraw,
  };

  factory MoveAnalysis.fromJson(Map<String, dynamic> json) {
    final ply = json['ply'] as int;
    final evalBefore = PositionEvaluation.fromJson(
      json['evalBefore'] as Map<String, dynamic>,
    );
    final rawPv = (json['principalVariation'] as List<dynamic>? ?? const [])
        .cast<String>();
    final fallbackPv = rawPv.isNotEmpty || evalBefore.multiPvLines.isEmpty
        ? rawPv
        : evalBefore.multiPvLines.first.movesUci;

    return MoveAnalysis(
      gameId: (json['gameId'] as String?) ?? '',
      positionIndex: (json['positionIndex'] as int?) ?? ply,
      ply: ply,
      moveNumber: json['moveNumber'] as int,
      side: PlayerColor.values.byName(json['side'] as String),
      fenBefore: json['fenBefore'] as String,
      fenAfter: json['fenAfter'] as String,
      playedMoveSan: json['playedMoveSan'] as String,
      playedMoveUci: json['playedMoveUci'] as String,
      bestMoveUci: json['bestMoveUci'] as String?,
      bestMoveSan: json['bestMoveSan'] as String?,
      evalBefore: evalBefore,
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
      principalVariation: List<String>.unmodifiable(fallbackPv),
      analysisDepth: (json['analysisDepth'] as int?) ?? evalBefore.depth,
      forcedMateAvailable: (json['forcedMateAvailable'] as bool?) ?? false,
      forcedMateMissed: (json['forcedMateMissed'] as bool?) ?? false,
      outcomeProspectChanged:
          (json['outcomeProspectChanged'] as bool?) ?? false,
      explanation: json['explanation'] as String?,
      isCheckmate: (json['isCheckmate'] as bool?) ?? false,
      isStalemate: (json['isStalemate'] as bool?) ?? false,
      isDraw: (json['isDraw'] as bool?) ?? false,
    );
  }
}
