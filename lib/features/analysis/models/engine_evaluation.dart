import '../../../data/models/game_result.dart';
import 'position_evaluation.dart';

/// Complete engine evaluation for a specific chess position (White-positive convention).
///
/// [centipawnScore] and [mateScore] are strictly separated:
/// - Centipawn scores are in [centipawnScore] (positive favors White, negative favors Black),
///   with [mateScore] == null.
/// - Forced mate distances are in [mateScore] (+N means White mates in N, -N means Black
///   mates in N), with [centipawnScore] == null.
class EngineEvaluation {
  const EngineEvaluation({
    required this.fen,
    required this.sideToMove,
    required this.depth,
    required this.analyzedAtUtc,
    this.centipawnScore,
    this.mateScore,
    this.nodes = 0,
    this.nodesPerSecond = 0,
    this.principalVariation = const [],
    this.bestMove,
    this.multiPvLines = const [],
    this.isTerminal = false,
    this.matedSide,
  }) : assert(
         centipawnScore == null || mateScore == null,
         'centipawnScore and mateScore are mutually exclusive',
       );

  /// FEN string of the evaluated position.
  final String fen;

  /// Centipawn score from White's perspective (+ favors White, - favors Black).
  final int? centipawnScore;

  /// Mate-in-N distance from White's perspective (+N White mates, -N Black mates).
  final int? mateScore;

  /// Side to move in [fen].
  final PlayerColor sideToMove;

  /// Search depth completed by the engine.
  final int depth;

  /// Total nodes searched.
  final int nodes;

  /// Search speed in nodes per second.
  final int nodesPerSecond;

  /// Top principal variation move list in UCI notation (e.g. `['e2e4', 'e7e5']`).
  final List<String> principalVariation;

  /// Best move in UCI notation (e.g. `e2e4`, `e7e8q`), or null for terminal positions.
  final String? bestMove;

  /// UTC timestamp when the evaluation finished.
  final DateTime analyzedAtUtc;

  /// MultiPV candidate lines returned by the engine (White-positive).
  final List<PvLine> multiPvLines;

  /// True when the position is terminal (checkmate or stalemate, `bestmove (none)`).
  final bool isTerminal;

  /// Identifies the checkmated side on terminal checkmate positions.
  final PlayerColor? matedSide;

  bool get isMate => mateScore != null || matedSide != null;

  factory EngineEvaluation.fromPositionEvaluation({
    required String fen,
    required PlayerColor sideToMove,
    required PositionEvaluation evaluation,
    DateTime? analyzedAtUtc,
  }) {
    final topPv = evaluation.multiPvLines.isNotEmpty
        ? evaluation.multiPvLines.first.movesUci
        : const <String>[];
    final hasMate = evaluation.whiteMateIn != null;

    return EngineEvaluation(
      fen: fen,
      centipawnScore: hasMate ? null : evaluation.whiteCp,
      mateScore: evaluation.whiteMateIn,
      sideToMove: sideToMove,
      depth: evaluation.depth,
      nodes: evaluation.nodes ?? 0,
      nodesPerSecond: evaluation.nps ?? 0,
      principalVariation: List<String>.unmodifiable(topPv),
      bestMove: evaluation.bestMoveUci,
      analyzedAtUtc: (analyzedAtUtc ?? DateTime.now()).toUtc(),
      multiPvLines: List<PvLine>.unmodifiable(evaluation.multiPvLines),
      isTerminal: evaluation.isTerminal,
      matedSide: evaluation.matedSide,
    );
  }

  /// Converts to the pipeline's normalized [PositionEvaluation] representation.
  PositionEvaluation toPositionEvaluation() {
    return PositionEvaluation(
      whiteCp: mateScore != null ? null : centipawnScore,
      whiteMateIn: mateScore,
      bestMoveUci: bestMove,
      depth: depth,
      nodes: nodes,
      nps: nodesPerSecond,
      multiPvLines: multiPvLines,
      isTerminal: isTerminal,
      matedSide: matedSide,
    );
  }

  Map<String, dynamic> toJson() => {
    'fen': fen,
    'centipawnScore': centipawnScore,
    'mateScore': mateScore,
    'sideToMove': sideToMove.name,
    'depth': depth,
    'nodes': nodes,
    'nodesPerSecond': nodesPerSecond,
    'principalVariation': principalVariation,
    'bestMove': bestMove,
    'analyzedAtUtc': analyzedAtUtc.toUtc().toIso8601String(),
    'multiPvLines': multiPvLines.map((l) => l.toJson()).toList(),
    'isTerminal': isTerminal,
    'matedSide': matedSide?.name,
  };

  factory EngineEvaluation.fromJson(Map<String, dynamic> json) {
    final matedRaw = json['matedSide'] as String?;
    final mate = json['mateScore'] as int?;
    return EngineEvaluation(
      fen: json['fen'] as String,
      centipawnScore: mate != null ? null : json['centipawnScore'] as int?,
      mateScore: mate,
      sideToMove: PlayerColor.values.byName(json['sideToMove'] as String),
      depth: (json['depth'] as int?) ?? 0,
      nodes: (json['nodes'] as int?) ?? 0,
      nodesPerSecond: (json['nodesPerSecond'] as int?) ?? 0,
      principalVariation:
          (json['principalVariation'] as List<dynamic>? ?? const [])
              .cast<String>(),
      bestMove: json['bestMove'] as String?,
      analyzedAtUtc: DateTime.parse(json['analyzedAtUtc'] as String).toUtc(),
      multiPvLines: (json['multiPvLines'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(PvLine.fromJson)
          .toList(),
      isTerminal: (json['isTerminal'] as bool?) ?? false,
      matedSide: matedRaw != null ? PlayerColor.values.byName(matedRaw) : null,
    );
  }
}
