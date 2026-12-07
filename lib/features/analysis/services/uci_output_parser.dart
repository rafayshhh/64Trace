import '../../../data/models/game_result.dart';
import '../models/position_evaluation.dart';

/// Parsed `info` line from a UCI engine (raw side-to-move POV before normalization).
class UciInfoLine {
  const UciInfoLine({
    required this.depth,
    required this.multiPv,
    this.cp,
    this.mate,
    this.isBound = false,
    this.nodes,
    this.nps,
    this.pv = const [],
  });

  final int depth;
  final int multiPv;
  final int? cp;
  final int? mate;
  final bool isBound;
  final int? nodes;
  final int? nps;
  final List<String> pv;
}

/// Pure UCI text parser shared across Android and Web Stockfish drivers.
abstract final class UciOutputParser {
  /// Extracts the active side to move from a standard FEN string.
  static PlayerColor sideToMoveFromFen(String fen) {
    final parts = fen.trim().split(RegExp(r'\s+'));
    if (parts.length >= 2 && parts[1] == 'b') {
      return PlayerColor.black;
    }
    return PlayerColor.white;
  }

  /// Parses `id name <engine name>` lines; returns null otherwise.
  static String? parseIdName(String line) {
    final trimmed = line.trim();
    if (!trimmed.startsWith('id name ')) return null;
    final name = trimmed.substring('id name '.length).trim();
    return name.isEmpty ? null : name;
  }

  /// Parses `bestmove <move>` lines; returns null if line is not `bestmove`,
  /// or `'(none)'` / move string when present.
  static String? parseBestMove(String line) {
    final trimmed = line.trim();
    if (!trimmed.startsWith('bestmove ')) return null;
    final tokens = trimmed.split(RegExp(r'\s+'));
    if (tokens.length < 2) return null;
    final move = tokens[1];
    return move == '(none)' ? null : move;
  }

  /// Parses a UCI `info ...` line containing `score` and `pv`.
  static UciInfoLine? parseInfoLine(String line) {
    final trimmed = line.trim();
    if (!trimmed.startsWith('info ')) return null;
    final tokens = trimmed.split(RegExp(r'\s+'));

    var depth = 0;
    var multiPv = 1;
    int? cp;
    int? mate;
    var isBound = false;
    int? nodes;
    int? nps;
    var pv = const <String>[];

    for (var i = 1; i < tokens.length; i++) {
      final token = tokens[i];
      if (token == 'depth' && i + 1 < tokens.length) {
        depth = int.tryParse(tokens[++i]) ?? depth;
      } else if (token == 'multipv' && i + 1 < tokens.length) {
        multiPv = int.tryParse(tokens[++i]) ?? multiPv;
      } else if (token == 'nodes' && i + 1 < tokens.length) {
        nodes = int.tryParse(tokens[++i]);
      } else if (token == 'nps' && i + 1 < tokens.length) {
        nps = int.tryParse(tokens[++i]);
      } else if (token == 'score' && i + 2 < tokens.length) {
        final kind = tokens[++i];
        final value = int.tryParse(tokens[++i]);
        if (kind == 'cp') {
          cp = value;
        } else if (kind == 'mate') {
          mate = value;
        }
        if (i + 1 < tokens.length &&
            (tokens[i + 1] == 'upperbound' || tokens[i + 1] == 'lowerbound')) {
          isBound = true;
          i++;
        }
      } else if (token == 'pv' && i + 1 < tokens.length) {
        pv = tokens.sublist(i + 1);
        break;
      }
    }

    if (cp == null && mate == null) return null;
    return UciInfoLine(
      depth: depth,
      multiPv: multiPv,
      cp: cp,
      mate: mate,
      isBound: isBound,
      nodes: nodes,
      nps: nps,
      pv: pv,
    );
  }

  /// Converts a [UciInfoLine] (side-to-move POV) to a White-normalized [PvLine].
  static PvLine toWhitePvLine(UciInfoLine info, PlayerColor sideToMove) {
    final sign = sideToMove == PlayerColor.white ? 1 : -1;
    return PvLine(
      multiPvIndex: info.multiPv,
      depth: info.depth,
      whiteCp: info.cp != null ? info.cp! * sign : null,
      whiteMateIn: info.mate != null ? info.mate! * sign : null,
      movesUci: info.pv,
      nodes: info.nodes,
      nps: info.nps,
    );
  }
}
