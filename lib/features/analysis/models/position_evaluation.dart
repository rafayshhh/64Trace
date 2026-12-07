import '../../../data/models/game_result.dart';

/// A single principal variation line returned by the engine (White-normalized).
class PvLine {
  const PvLine({
    required this.multiPvIndex,
    required this.depth,
    this.whiteCp,
    this.whiteMateIn,
    this.movesUci = const [],
    this.nodes,
    this.nps,
  });

  /// 1-based MultiPV line index.
  final int multiPvIndex;
  final int depth;

  /// Centipawn score from White's perspective (positive favors White).
  final int? whiteCp;

  /// Forced mate distance from White's perspective (+N = White mates in N, -N = Black mates in N).
  final int? whiteMateIn;

  final List<String> movesUci;
  final int? nodes;
  final int? nps;

  String? get primaryMoveUci => movesUci.isNotEmpty ? movesUci.first : null;

  bool get isMate => whiteMateIn != null;

  Map<String, dynamic> toJson() => {
    'multiPvIndex': multiPvIndex,
    'depth': depth,
    'whiteCp': whiteCp,
    'whiteMateIn': whiteMateIn,
    'movesUci': movesUci,
    'nodes': nodes,
    'nps': nps,
  };

  factory PvLine.fromJson(Map<String, dynamic> json) {
    return PvLine(
      multiPvIndex: (json['multiPvIndex'] as int?) ?? 1,
      depth: (json['depth'] as int?) ?? 0,
      whiteCp: json['whiteCp'] as int?,
      whiteMateIn: json['whiteMateIn'] as int?,
      movesUci: (json['movesUci'] as List<dynamic>? ?? const []).cast<String>(),
      nodes: json['nodes'] as int?,
      nps: json['nps'] as int?,
    );
  }
}

/// Engine evaluation of a single chess position, normalized to White's perspective.
class PositionEvaluation {
  const PositionEvaluation({
    this.whiteCp,
    this.whiteMateIn,
    this.bestMoveUci,
    this.depth = 0,
    this.nodes,
    this.nps,
    this.multiPvLines = const [],
    this.isTerminal = false,
    this.matedSide,
  });

  /// Score in centipawns from White's perspective (+ favors White, - favors Black).
  final int? whiteCp;

  /// Mate in N moves from White's perspective (+N White mates, -N Black mates).
  final int? whiteMateIn;

  /// Engine's top recommended move in UCI notation (e.g. `e2e4`, `e7e8q`).
  final String? bestMoveUci;

  final int depth;
  final int? nodes;
  final int? nps;
  final List<PvLine> multiPvLines;
  final bool isTerminal;

  /// Set on terminal checkmate positions so White/Black checkmate never relies on signed zero.
  final PlayerColor? matedSide;

  bool get isMate => whiteMateIn != null || matedSide != null;

  /// Returns centipawns from [side]'s perspective, or null if this is a mate score.
  int? centipawnsFor(PlayerColor side) {
    if (whiteCp == null) return null;
    return side == PlayerColor.white ? whiteCp : -whiteCp!;
  }

  /// Returns mate-in-N from [side]'s perspective (+N side mates, -N side gets mated).
  int? mateFor(PlayerColor side) {
    if (matedSide != null) {
      return matedSide == side ? 0 : 0;
    }
    if (whiteMateIn == null) return null;
    return side == PlayerColor.white ? whiteMateIn : -whiteMateIn!;
  }

  Map<String, dynamic> toJson() => {
    'whiteCp': whiteCp,
    'whiteMateIn': whiteMateIn,
    'bestMoveUci': bestMoveUci,
    'depth': depth,
    'nodes': nodes,
    'nps': nps,
    'multiPvLines': multiPvLines.map((l) => l.toJson()).toList(),
    'isTerminal': isTerminal,
    'matedSide': matedSide?.name,
  };

  factory PositionEvaluation.fromJson(Map<String, dynamic> json) {
    return PositionEvaluation(
      whiteCp: json['whiteCp'] as int?,
      whiteMateIn: json['whiteMateIn'] as int?,
      bestMoveUci: json['bestMoveUci'] as String?,
      depth: (json['depth'] as int?) ?? 0,
      nodes: json['nodes'] as int?,
      nps: json['nps'] as int?,
      multiPvLines: (json['multiPvLines'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(PvLine.fromJson)
          .toList(),
      isTerminal: (json['isTerminal'] as bool?) ?? false,
      matedSide: json['matedSide'] != null
          ? PlayerColor.values.byName(json['matedSide'] as String)
          : null,
    );
  }
}
