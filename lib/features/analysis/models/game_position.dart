import 'package:flutter/foundation.dart';

import '../../../data/models/game_result.dart';

/// Immutable snapshot of a validated board position during a chess game replay.
///
/// Position `0` is the initial board position ([isInitial] == true); positions
/// `1..N` correspond deterministically to each legal half-move in the mainline.
@immutable
class GamePosition {
  const GamePosition({
    required this.positionIndex,
    required this.moveNumber,
    required this.sideToMove,
    required this.fen,
    required this.isInitial,
    required this.isFinal,
    this.playedBy,
    this.sanNotation,
    this.uciNotation,
    this.isCapture = false,
    this.isCheck = false,
    this.isPromotion = false,
    this.comments = const [],
    this.nags = const [],
    this.hasVariations = false,
  });

  /// Deterministic 0-based position index (`0` = starting position).
  final int positionIndex;

  /// Full-move number in the game (`1`-based).
  ///
  /// For [isInitial], this equals the starting FEN fullmove counter;
  /// for subsequent positions, this equals the fullmove number of the move played.
  final int moveNumber;

  /// Side to move from [fen].
  final PlayerColor sideToMove;

  /// Side that played the move reaching this position (`null` when [isInitial]).
  final PlayerColor? playedBy;

  /// Normalized SAN of the move that reached this position (`null` when [isInitial]).
  final String? sanNotation;

  /// UCI notation of the move that reached this position (`null` when [isInitial]).
  final String? uciNotation;

  /// Canonical FEN representation of this board state.
  final String fen;

  /// True for the starting position (`positionIndex == 0`).
  final bool isInitial;

  /// True for the terminal mainline position (`positionIndex == totalHalfMoves`).
  final bool isFinal;

  /// True if the move reaching this position captured a piece (including en passant).
  final bool isCapture;

  /// True if the king to move in [fen] is currently in check.
  final bool isCheck;

  /// True if the move reaching this position was a pawn promotion.
  final bool isPromotion;

  /// PGN comments attached to this move node.
  final List<String> comments;

  /// Numeric Annotation Glyphs (`$n`, `!`, `?`, etc.) attached to this move node.
  final List<int> nags;

  /// True when alternative sideline variations branch from this move node.
  final bool hasVariations;

  /// Human-readable label such as `"1. e4"` or `"Initial position"`.
  String get moveLabel {
    if (isInitial || sanNotation == null || playedBy == null) {
      return 'Initial position';
    }
    return playedBy == PlayerColor.white
        ? '$moveNumber. $sanNotation'
        : '$moveNumber... $sanNotation';
  }
}
